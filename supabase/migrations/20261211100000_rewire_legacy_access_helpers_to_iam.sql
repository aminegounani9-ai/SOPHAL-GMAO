-- Migrate warehouse-specific grants into the new access namespace.
create table public.iam_warehouse_access (
  id uuid primary key default gen_random_uuid(),
  company_id uuid not null references public.companies(id) on delete restrict,
  warehouse_id uuid not null,
  user_id uuid not null,
  can_view boolean not null default false,
  can_issue boolean not null default false,
  created_by uuid,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint iam_warehouse_access_warehouse_fk foreign key(company_id,warehouse_id)
    references public.warehouses(company_id,id) on delete cascade,
  constraint iam_warehouse_access_member_fk foreign key(company_id,user_id)
    references public.company_members(company_id,user_id) on delete cascade,
  unique(company_id,warehouse_id,user_id)
);
insert into public.iam_warehouse_access(company_id,warehouse_id,user_id,can_view,can_issue,created_at)
select company_id,warehouse_id,user_id,can_view,can_issue,created_at
from public.warehouse_user_access
on conflict(company_id,warehouse_id,user_id) do nothing;
alter table public.iam_warehouse_access enable row level security;
create policy iam_warehouse_access_select on public.iam_warehouse_access for select to authenticated
using (user_id=auth.uid() or private.iam_has_permission(company_id,'iam.assignments','view',(select w.org_node_id from public.warehouses w where w.company_id=iam_warehouse_access.company_id and w.id=iam_warehouse_access.warehouse_id)));
create policy iam_warehouse_access_insert on public.iam_warehouse_access for insert to authenticated
with check (private.iam_has_permission(company_id,'iam.assignments','assign',(select w.org_node_id from public.warehouses w where w.company_id=iam_warehouse_access.company_id and w.id=iam_warehouse_access.warehouse_id)));
create policy iam_warehouse_access_update on public.iam_warehouse_access for update to authenticated
using (private.iam_has_permission(company_id,'iam.assignments','assign',(select w.org_node_id from public.warehouses w where w.company_id=iam_warehouse_access.company_id and w.id=iam_warehouse_access.warehouse_id)))
with check (private.iam_has_permission(company_id,'iam.assignments','assign',(select w.org_node_id from public.warehouses w where w.company_id=iam_warehouse_access.company_id and w.id=iam_warehouse_access.warehouse_id)));
create policy iam_warehouse_access_delete on public.iam_warehouse_access for delete to authenticated
using (private.iam_has_permission(company_id,'iam.assignments','assign',(select w.org_node_id from public.warehouses w where w.company_id=iam_warehouse_access.company_id and w.id=iam_warehouse_access.warehouse_id)));
create trigger iam_audit_warehouse_access after insert or update or delete on public.iam_warehouse_access
for each row execute function private.capture_iam_activity_history();

create or replace function private.iam_user_has_org_scope(p_company_id uuid,p_node_id uuid)
returns boolean
language sql stable security definer
set search_path=''
as $$
  select exists(
    select 1 from public.company_members m
    where m.company_id=p_company_id and m.user_id=(select auth.uid()) and m.is_active and m.role='owner'
  ) or (
    exists(select 1 from public.company_members m where m.company_id=p_company_id and m.user_id=(select auth.uid()) and m.is_active)
    and p_node_id is not null
    and exists(
      with recursive ancestors(id,parent_id) as (
        select n.id,n.parent_id from public.iam_org_nodes n where n.company_id=p_company_id and n.id=p_node_id
        union all
        select n.id,n.parent_id from public.iam_org_nodes n join ancestors a on n.id=a.parent_id where n.company_id=p_company_id
      )
      select 1
      from ancestors a
      where exists(
        select 1 from public.iam_assignments x
        where x.company_id=p_company_id and x.user_id=(select auth.uid()) and x.org_node_id=a.id
          and x.is_active and (x.valid_until is null or x.valid_until>=current_date)
      )
      or exists(
        select 1 from public.iam_user_personnel_links l
        join public.iam_assignments x on x.company_id=l.company_id and x.personnel_id=l.personnel_id
        where l.company_id=p_company_id and l.user_id=(select auth.uid()) and x.org_node_id=a.id
          and x.is_active and (x.valid_until is null or x.valid_until>=current_date)
      )
    )
  );
$$;
revoke all on function private.iam_user_has_org_scope(uuid,uuid) from public,anon;
grant execute on function private.iam_user_has_org_scope(uuid,uuid) to authenticated,service_role;

create or replace function private.iam_user_has_assignment_within(p_company_id uuid,p_user_id uuid,p_scope_node_id uuid)
returns boolean
language sql stable security definer
set search_path=''
as $$
  select p_scope_node_id is not null and (
    exists(
      with recursive assigned_nodes(node_id) as (
        select x.org_node_id from public.iam_assignments x
        where x.company_id=p_company_id and x.user_id=p_user_id and x.is_active and (x.valid_until is null or x.valid_until>=current_date)
        union
        select x.org_node_id from public.iam_user_personnel_links l
        join public.iam_assignments x on x.company_id=l.company_id and x.personnel_id=l.personnel_id
        where l.company_id=p_company_id and l.user_id=p_user_id and x.is_active and (x.valid_until is null or x.valid_until>=current_date)
      ),
      ancestors(id,parent_id) as (
        select n.id,n.parent_id from public.iam_org_nodes n join assigned_nodes a on a.node_id=n.id where n.company_id=p_company_id
        union all
        select n.id,n.parent_id from public.iam_org_nodes n join ancestors a on n.id=a.parent_id where n.company_id=p_company_id
      )
      select 1 from ancestors where id=p_scope_node_id
    )
  );
$$;
revoke all on function private.iam_user_has_assignment_within(uuid,uuid,uuid) from public,anon;
grant execute on function private.iam_user_has_assignment_within(uuid,uuid,uuid) to authenticated,service_role;

create or replace function private.iam_has_permission(
  p_company_id uuid,p_module_key text,p_action_key text,p_node_id uuid default null
)
returns boolean language plpgsql stable security definer set search_path=''
as $$
declare actor uuid := auth.uid();
begin
 if actor is null then return false; end if;
 if exists(select 1 from public.company_members m where m.company_id=p_company_id and m.user_id=actor and m.is_active and m.role='owner') then return true; end if;
 if not exists(select 1 from public.company_members m where m.company_id=p_company_id and m.user_id=actor and m.is_active) then return false; end if;
 if exists(
   select 1 from public.iam_user_permissions up
   where up.company_id=p_company_id and up.user_id=actor and up.module_key=p_module_key and up.action_key=p_action_key and not up.is_allowed
     and (up.org_node_id is null
       or (p_node_id is null and private.iam_user_has_assignment_within(p_company_id,actor,up.org_node_id))
       or (p_node_id is not null and exists(
         with recursive ancestors(id,parent_id) as (
           select n.id,n.parent_id from public.iam_org_nodes n where n.company_id=p_company_id and n.id=p_node_id
           union all select n.id,n.parent_id from public.iam_org_nodes n join ancestors a on n.id=a.parent_id where n.company_id=p_company_id
         ) select 1 from ancestors where id=up.org_node_id
       ) and private.iam_user_has_org_scope(p_company_id,p_node_id)))
 ) then return false; end if;
 if exists(
   select 1 from public.iam_user_roles ur
   join public.iam_role_permissions rp on rp.company_id=ur.company_id and rp.role_id=ur.role_id
   where ur.company_id=p_company_id and ur.user_id=actor and rp.module_key=p_module_key and rp.action_key=p_action_key and not rp.is_allowed
     and (rp.org_node_id is null
       or (p_node_id is null and private.iam_user_has_assignment_within(p_company_id,actor,rp.org_node_id))
       or (p_node_id is not null and exists(
         with recursive ancestors(id,parent_id) as (
           select n.id,n.parent_id from public.iam_org_nodes n where n.company_id=p_company_id and n.id=p_node_id
           union all select n.id,n.parent_id from public.iam_org_nodes n join ancestors a on n.id=a.parent_id where n.company_id=p_company_id
         ) select 1 from ancestors where id=rp.org_node_id
       ) and private.iam_user_has_org_scope(p_company_id,p_node_id)))
 ) then return false; end if;
 return
   exists(select 1 from public.iam_user_permissions up
     where up.company_id=p_company_id and up.user_id=actor and up.module_key=p_module_key and up.action_key=p_action_key and up.is_allowed
       and (up.org_node_id is null
         or (p_node_id is null and private.iam_user_has_assignment_within(p_company_id,actor,up.org_node_id))
         or (p_node_id is not null and exists(
           with recursive ancestors(id,parent_id) as (
             select n.id,n.parent_id from public.iam_org_nodes n where n.company_id=p_company_id and n.id=p_node_id
             union all select n.id,n.parent_id from public.iam_org_nodes n join ancestors a on n.id=a.parent_id where n.company_id=p_company_id
           ) select 1 from ancestors where id=up.org_node_id
         ) and private.iam_user_has_org_scope(p_company_id,p_node_id))))
   or exists(select 1 from public.iam_user_roles ur
     join public.iam_role_permissions rp on rp.company_id=ur.company_id and rp.role_id=ur.role_id
     where ur.company_id=p_company_id and ur.user_id=actor and rp.module_key=p_module_key and rp.action_key=p_action_key and rp.is_allowed
       and (rp.org_node_id is null
         or (p_node_id is null and private.iam_user_has_assignment_within(p_company_id,actor,rp.org_node_id))
         or (p_node_id is not null and exists(
           with recursive ancestors(id,parent_id) as (
             select n.id,n.parent_id from public.iam_org_nodes n where n.company_id=p_company_id and n.id=p_node_id
             union all select n.id,n.parent_id from public.iam_org_nodes n join ancestors a on n.id=a.parent_id where n.company_id=p_company_id
           ) select 1 from ancestors where id=rp.org_node_id
         ) and private.iam_user_has_org_scope(p_company_id,p_node_id))));
end;
$$;
revoke all on function private.iam_has_permission(uuid,text,text,uuid) from public,anon;
grant execute on function private.iam_has_permission(uuid,text,text,uuid) to authenticated,service_role;

create or replace function private.has_company_access(_company_id uuid,_roles text[] default null)
returns boolean language sql stable security definer set search_path=''
as $$
 select exists(select 1 from public.company_members m where m.company_id=_company_id and m.user_id=(select auth.uid()) and m.is_active
   and (_roles is null or ('owner'=any(_roles) and m.role='owner')))
$$;
create or replace function private.has_company_role(p_company_id uuid,p_roles text[])
returns boolean language sql stable security definer set search_path=''
as $$
 select exists(select 1 from public.company_members m where m.company_id=p_company_id and m.user_id=(select auth.uid()) and m.is_active and m.role='owner' and 'owner'=any(p_roles))
$$;

create or replace function private.has_module_permission(_company_id uuid,_module_keys text[],_permission text)
returns boolean language sql stable security definer set search_path=''
as $$
 select exists(
   select 1 from unnest(_module_keys) as k(module_key)
   where private.iam_has_permission(_company_id,k.module_key,
     case _permission when 'issue' then 'create' when 'receive' then 'create'
       when 'transfer' then 'assign' when 'inventory' then 'edit' else _permission end,null)
 )
$$;

create or replace function private.has_scope_assignment(
 _company_id uuid,_permission text,_management_id uuid,_site_id uuid,_service_id uuid,
 _department_id uuid,_unit_id uuid,_equipment_id uuid,_warehouse_id uuid
)
returns boolean language plpgsql stable security definer set search_path=''
as $$
declare node_id uuid;
begin
 if _equipment_id is not null then select e.org_node_id into node_id from public.org_equipment e where e.company_id=_company_id and e.id=_equipment_id; end if;
 if node_id is null and _warehouse_id is not null then select w.org_node_id into node_id from public.warehouses w where w.company_id=_company_id and w.id=_warehouse_id; end if;
 node_id:=coalesce(node_id,_unit_id,_service_id,_department_id,_site_id,_management_id);
 return private.iam_user_has_org_scope(_company_id,node_id);
end;
$$;

create or replace function private.has_user_scope(_company_id uuid,_scope_type text,_scope_id uuid)
returns boolean language plpgsql stable security definer set search_path=''
as $$
declare node_id uuid;
begin
 if _scope_type in ('management','direction','site','service','department','unit','team') then node_id:=_scope_id;
 elsif _scope_type='equipment' then select e.org_node_id into node_id from public.org_equipment e where e.company_id=_company_id and e.id=_scope_id;
 elsif _scope_type='warehouse' then select w.org_node_id into node_id from public.warehouses w where w.company_id=_company_id and w.id=_scope_id;
 end if;
 return private.iam_user_has_org_scope(_company_id,node_id);
end;
$$;

create or replace function private.has_user_permission(_company_id uuid,_scope_type text,_scope_id uuid,_permission text)
returns boolean language sql stable security definer set search_path=''
as $$ select private.has_user_scope(_company_id,_scope_type,_scope_id) $$;

create or replace function private.has_any_scope_permission(_company_id uuid,_permission text)
returns boolean language sql stable security definer set search_path=''
as $$
 select exists(select 1 from public.company_members m where m.company_id=_company_id and m.user_id=(select auth.uid()) and m.is_active and m.role='owner')
 or exists(select 1 from public.iam_assignments a where a.company_id=_company_id and a.user_id=(select auth.uid()) and a.is_active and (a.valid_until is null or a.valid_until>=current_date))
 or exists(select 1 from public.iam_user_personnel_links l join public.iam_assignments a on a.company_id=l.company_id and a.personnel_id=l.personnel_id where l.company_id=_company_id and l.user_id=(select auth.uid()) and a.is_active and (a.valid_until is null or a.valid_until>=current_date))
$$;

create or replace function private.can_access_project_scope(_company_id uuid,_site_id uuid,_service_id uuid,_department_id uuid,_unit_id uuid,_equipment_id uuid,_permission text)
returns boolean language sql stable security definer set search_path=''
as $$
 select private.has_scope_assignment(_company_id,_permission,null,_site_id,_service_id,_department_id,_unit_id,_equipment_id,null)
$$;

create or replace function private.can_access_spare_part_scope(_company_id uuid,_site_id uuid,_unit_id uuid,_service_id uuid,_department_id uuid,_equipment_id uuid,_permission text default 'view')
returns boolean language sql stable security definer set search_path=''
as $$
 select private.has_scope_assignment(_company_id,_permission,null,_site_id,_service_id,_department_id,_unit_id,_equipment_id,null)
$$;

create or replace function private.can_access_warehouse(_company_id uuid,_warehouse_id uuid,_permission text default 'view')
returns boolean language sql stable security definer set search_path=''
as $$
 select exists(
  select 1 from public.warehouses w
  where w.company_id=_company_id and w.id=_warehouse_id
    and (
      private.iam_user_has_org_scope(_company_id,w.org_node_id)
      or exists(select 1 from public.iam_warehouse_access a where a.company_id=w.company_id and a.warehouse_id=w.id and a.user_id=(select auth.uid())
        and case _permission when 'view' then (a.can_view or a.can_issue) when 'issue' then a.can_issue else false end)
      or exists(select 1 from public.warehouse_unit_assignments a where a.company_id=w.company_id and a.warehouse_id=w.id and private.iam_user_has_org_scope(_company_id,a.org_node_id))
      or exists(select 1 from public.warehouse_service_assignments a where a.company_id=w.company_id and a.warehouse_id=w.id and private.iam_user_has_org_scope(_company_id,a.org_node_id))
    )
 )
$$;

create or replace function private.can_manage_warehouse_scope(_company_id uuid,_site_id uuid,_unit_id uuid,_service_id uuid,_department_id uuid,_equipment_id uuid,_permission text)
returns boolean language sql stable security definer set search_path=''
as $$
 select private.has_scope_assignment(_company_id,_permission,null,_site_id,_service_id,_department_id,_unit_id,_equipment_id,null)
$$;

create or replace function private.can_access_equipment_tag(_company_id uuid,_equipment_tag text,_permission text default 'view')
returns boolean language sql stable security definer set search_path=''
as $$
 select case when nullif(btrim(_equipment_tag),'') is null then private.has_any_scope_permission(_company_id,_permission)
 else exists(select 1 from public.org_equipment e where e.company_id=_company_id and e.equipment_tag=_equipment_tag and private.iam_user_has_org_scope(_company_id,e.org_node_id)) end
$$;
create or replace function private.can_manage_equipment_tag(_company_id uuid,_equipment_tag text,_permission text)
returns boolean language sql stable security definer set search_path=''
as $$ select private.can_access_equipment_tag(_company_id,_equipment_tag,_permission) $$;

create or replace function private.can_access_product(_company_id uuid,_product_id uuid,_permission text default 'view')
returns boolean language sql stable security definer set search_path=''
as $$
 select
   exists(select 1 from public.company_members m where m.company_id=_company_id and m.user_id=(select auth.uid()) and m.is_active and m.role='owner')
   or exists(select 1 from public.spare_part_unit_assignments a where a.company_id=_company_id and a.product_id=_product_id and private.iam_user_has_org_scope(_company_id,a.org_node_id))
   or exists(select 1 from public.spare_part_details d where d.company_id=_company_id and d.product_id=_product_id
       and (d.org_node_id is null or private.iam_user_has_org_scope(_company_id,d.org_node_id))
       and (d.equipment_tag is null or private.can_access_equipment_tag(_company_id,d.equipment_tag,'view')))
   or exists(select 1 from public.stock_movements m where m.company_id=_company_id and m.product_id=_product_id and private.can_access_warehouse(_company_id,m.warehouse_id,'view'))
$$;

create or replace function private.can_access_spare_request(_company_id uuid,_request_id uuid,_permission text default 'view')
returns boolean language sql stable security definer set search_path=''
as $$
 select exists(
  select 1 from public.spare_part_requests r
  where r.company_id=_company_id and r.id=_request_id
   and (
    (_permission='view' and r.requested_by=(select auth.uid()))
    or (
      private.has_module_permission(_company_id,array['requests','spareParts','engRequests'],_permission)
      and (
        private.iam_user_has_org_scope(_company_id,r.org_node_id)
        or exists(select 1 from public.spare_part_request_items i where i.company_id=r.company_id and i.request_id=r.id and i.warehouse_id is not null and private.can_access_warehouse(i.company_id,i.warehouse_id,_permission))
      )
    )
   )
 )
$$;

create or replace function private.can_access_stock_transfer(_company_id uuid,_transfer_id uuid,_permission text default 'view')
returns boolean language sql stable security definer set search_path=''
as $$
 select exists(select 1 from public.stock_transfers t where t.company_id=_company_id and t.id=_transfer_id and
  case _permission when 'view' then private.can_access_warehouse(_company_id,t.source_warehouse_id,'view') or private.can_access_warehouse(_company_id,t.destination_warehouse_id,'view')
   when 'approve' then private.can_access_warehouse(_company_id,t.source_warehouse_id,'approve')
   when 'transfer' then private.can_access_warehouse(_company_id,t.source_warehouse_id,'transfer')
   when 'receive' then private.can_access_warehouse(_company_id,t.destination_warehouse_id,'receive')
   else false end)
$$;

create or replace function private.can_view_org_site(_company_id uuid,_site_id uuid)
returns boolean language sql stable security definer set search_path=''
as $$ select private.iam_user_has_org_scope(_company_id,_site_id) $$;
create or replace function private.can_view_org_service(_company_id uuid,_service_id uuid)
returns boolean language sql stable security definer set search_path=''
as $$ select private.iam_user_has_org_scope(_company_id,_service_id) $$;
create or replace function private.can_view_org_unit(_company_id uuid,_unit_id uuid)
returns boolean language sql stable security definer set search_path=''
as $$ select private.iam_user_has_org_scope(_company_id,_unit_id) $$;
create or replace function private.can_view_org_department(_company_id uuid,_department_id uuid)
returns boolean language sql stable security definer set search_path=''
as $$ select private.iam_user_has_org_scope(_company_id,_department_id) $$;
create or replace function private.can_view_org_equipment(_company_id uuid,_equipment_id uuid)
returns boolean language sql stable security definer set search_path=''
as $$ select exists(select 1 from public.org_equipment e where e.company_id=_company_id and e.id=_equipment_id and private.iam_user_has_org_scope(_company_id,e.org_node_id)) $$;

create or replace function private.can_view_team_scope(_company_id uuid,_scope_type text,_scope_id uuid)
returns boolean language sql stable security definer set search_path=''
as $$ select private.has_user_scope(_company_id,_scope_type,_scope_id) $$;

