-- Backfill legacy warehouse user access into the shared scope assignment model.
insert into public.user_scope_assignments(
 company_id,user_id,scope_type,scope_id,can_view,can_issue
)
select a.company_id,a.user_id,'warehouse',a.warehouse_id,a.can_view,a.can_issue
from public.warehouse_user_access a
on conflict(company_id,user_id,scope_type,scope_id) do update
set can_view=public.user_scope_assignments.can_view or excluded.can_view,
    can_issue=public.user_scope_assignments.can_issue or excluded.can_issue;

-- Module permissions are explicit for every action; assigned roles provide
-- narrowly defined defaults for approvals and stock issues. Scope RLS remains mandatory.
create or replace function private.has_module_permission(
 _company_id uuid,_module_keys text[],_permission text
)
returns boolean
language sql stable security definer set search_path=''
as $function$
 select exists(
  select 1 from public.company_members m
  where m.company_id=_company_id and m.user_id=(select auth.uid()) and m.is_active
   and (
    m.role=any(array['owner','admin']::text[])
    or (
     _permission='approve'
     and (
      m.role=any(array['director','manager','supervisor','warehouse_manager','production_supervisor']::text[])
      or exists(select 1 from public.user_role_assignments r
       where r.company_id=_company_id and r.user_id=m.user_id
        and r.role_key=any(array['director','manager','supervisor','warehouse_manager','production_supervisor']::text[]))
     )
    )
    or (
     _permission='issue'
     and (
      m.role=any(array['warehouse','warehouse_manager','storekeeper','stock_controller']::text[])
      or exists(select 1 from public.user_role_assignments r
       where r.company_id=_company_id and r.user_id=m.user_id
        and r.role_key=any(array['warehouse','warehouse_manager','storekeeper','stock_controller']::text[]))
     )
    )
    or exists(
     select 1 from public.user_module_permissions p
     where p.company_id=_company_id and p.user_id=m.user_id
      and p.module_key=any(_module_keys)
      and case _permission
       when 'view' then p.can_view
       when 'create' then p.can_create
       when 'edit' then p.can_edit
       when 'delete' then p.can_delete
       when 'approve' then p.can_approve
       when 'issue' then p.can_issue
       when 'receive' then p.can_receive
       when 'transfer' then p.can_transfer
       when 'inventory' then p.can_inventory
       else false
      end
    )
   )
 );
$function$;

-- Warehouse access now reads only the shared scope assignment table.
-- Site/service/unit associations attached to a warehouse are also honored.
create or replace function private.can_access_warehouse(
 _company_id uuid,_warehouse_id uuid,_permission text default 'view'
)
returns boolean
language sql stable security definer set search_path=''
as $function$
 select private.has_company_access(_company_id,array['owner','admin'])
 or exists(
  select 1
  from public.warehouses w
  left join public.org_equipment e on e.company_id=w.company_id and e.id=w.equipment_id
  left join public.org_units u on u.company_id=w.company_id and u.id=coalesce(w.unit_id,e.unit_id)
  left join public.org_departments d on d.company_id=w.company_id and d.id=coalesce(w.department_id,e.department_id,u.department_id)
  left join public.org_services sv on sv.company_id=w.company_id and sv.id=coalesce(w.service_id,e.service_id,u.service_id,d.service_id)
  left join public.org_sites st on st.company_id=w.company_id and st.id=coalesce(w.site_id,e.site_id,u.site_id,d.site_id,sv.site_id)
  where w.company_id=_company_id and w.id=_warehouse_id
   and private.has_scope_assignment(
    _company_id,_permission,st.management_id,
    coalesce(w.site_id,e.site_id,u.site_id,d.site_id,sv.site_id),
    coalesce(w.service_id,e.service_id,u.service_id,d.service_id),
    coalesce(w.department_id,e.department_id,u.department_id,d.id),
    coalesce(w.unit_id,e.unit_id,u.id),
    coalesce(w.equipment_id,e.id),w.id
   )
 )
 or exists(
  select 1
  from public.warehouses w
  join public.warehouse_unit_assignments wa on wa.company_id=w.company_id and wa.warehouse_id=w.id
  join public.org_units au on au.company_id=wa.company_id and au.id=wa.unit_id
  left join public.org_services asv on asv.company_id=au.company_id and asv.id=au.service_id
  left join public.org_sites ast on ast.company_id=au.company_id and ast.id=coalesce(au.site_id,asv.site_id)
  where w.company_id=_company_id and w.id=_warehouse_id
   and private.has_scope_assignment(
    _company_id,_permission,coalesce(asv.management_id,ast.management_id),
    coalesce(au.site_id,asv.site_id),au.service_id,null,au.id,null,w.id
   )
 )
 or exists(
  select 1
  from public.warehouses w
  join public.warehouse_service_assignments ws on ws.company_id=w.company_id and ws.warehouse_id=w.id
  join public.org_services asv on asv.company_id=ws.company_id and asv.id=ws.service_id
  left join public.org_sites ast on ast.company_id=asv.company_id and ast.id=asv.site_id
  where w.company_id=_company_id and w.id=_warehouse_id
   and private.has_scope_assignment(
    _company_id,_permission,coalesce(asv.management_id,ast.management_id),
    asv.site_id,asv.id,null,null,null,w.id
   )
 );
$function$;

-- Keep the legacy table as a compatibility mirror while the unified assignment
-- table becomes the authorization source for both stock and engineering.
create or replace function public.save_warehouse_configuration(
 p_company_id uuid,p_warehouse_id uuid,
 p_service_ids uuid[] default '{}'::uuid[],
 p_unit_ids uuid[] default '{}'::uuid[],
 p_user_ids uuid[] default '{}'::uuid[]
)
returns void
language plpgsql security definer set search_path=''
as $function$
begin
 if not private.has_company_access(p_company_id,array['owner','admin']) then
  raise exception 'Accès administrateur requis pour configurer un entrepôt';
 end if;
 if not exists(select 1 from public.warehouses where id=p_warehouse_id and company_id=p_company_id) then
  raise exception 'Entrepôt introuvable';
 end if;
 if exists(select 1 from unnest(coalesce(p_service_ids,'{}'::uuid[])) x(id)
   where not exists(select 1 from public.org_services s where s.id=x.id and s.company_id=p_company_id)) then
  raise exception 'Service invalide pour cette société';
 end if;
 if exists(select 1 from unnest(coalesce(p_unit_ids,'{}'::uuid[])) x(id)
   where not exists(select 1 from public.org_units u where u.id=x.id and u.company_id=p_company_id)) then
  raise exception 'Unité invalide pour cette société';
 end if;
 if exists(select 1 from unnest(coalesce(p_user_ids,'{}'::uuid[])) x(id)
   where not exists(select 1 from public.company_members cm where cm.company_id=p_company_id and cm.user_id=x.id and cm.is_active)) then
  raise exception 'Utilisateur invalide pour cette société';
 end if;

 delete from public.warehouse_service_assignments where company_id=p_company_id and warehouse_id=p_warehouse_id;
 insert into public.warehouse_service_assignments(company_id,warehouse_id,service_id)
  select p_company_id,p_warehouse_id,x from unnest(coalesce(p_service_ids,'{}'::uuid[])) x;

 delete from public.warehouse_unit_assignments where company_id=p_company_id and warehouse_id=p_warehouse_id;
 insert into public.warehouse_unit_assignments(company_id,warehouse_id,unit_id)
  select p_company_id,p_warehouse_id,x from unnest(coalesce(p_unit_ids,'{}'::uuid[])) x;

 delete from public.user_scope_assignments
 where company_id=p_company_id and scope_type='warehouse' and scope_id=p_warehouse_id
  and not (user_id=any(coalesce(p_user_ids,'{}'::uuid[])));

 insert into public.user_scope_assignments(company_id,user_id,scope_type,scope_id,can_view,can_issue)
 select p_company_id,cm.user_id,'warehouse',p_warehouse_id,true,
  (cm.role=any(array['warehouse','warehouse_manager','storekeeper','stock_controller']::text[])
   or exists(select 1 from public.user_role_assignments r
    where r.company_id=cm.company_id and r.user_id=cm.user_id
     and r.role_key=any(array['warehouse','warehouse_manager','storekeeper','stock_controller']::text[])))
 from public.company_members cm
 where cm.company_id=p_company_id and cm.user_id=any(coalesce(p_user_ids,'{}'::uuid[])) and cm.is_active
 on conflict(company_id,user_id,scope_type,scope_id) do update
 set can_view=true;

 delete from public.warehouse_user_access where company_id=p_company_id and warehouse_id=p_warehouse_id;
 insert into public.warehouse_user_access(company_id,warehouse_id,user_id,can_view,can_issue)
 select p_company_id,p_warehouse_id,a.user_id,a.can_view,a.can_issue
 from public.user_scope_assignments a
 where a.company_id=p_company_id and a.scope_type='warehouse' and a.scope_id=p_warehouse_id
  and a.user_id=any(coalesce(p_user_ids,'{}'::uuid[]));
end;
$function$;
