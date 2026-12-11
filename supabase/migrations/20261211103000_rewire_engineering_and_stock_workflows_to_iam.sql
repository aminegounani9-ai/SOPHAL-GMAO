create or replace function private.iam_user_has_org_scope_for_user(p_company_id uuid,p_user_id uuid,p_node_id uuid)
returns boolean language sql stable security definer set search_path=''
as $$
 select exists(select 1 from public.company_members m where m.company_id=p_company_id and m.user_id=p_user_id and m.is_active and m.role='owner')
 or (
  exists(select 1 from public.company_members m where m.company_id=p_company_id and m.user_id=p_user_id and m.is_active)
  and p_node_id is not null
  and exists(
   with recursive ancestors(id,parent_id) as (
    select n.id,n.parent_id from public.iam_org_nodes n where n.company_id=p_company_id and n.id=p_node_id
    union all select n.id,n.parent_id from public.iam_org_nodes n join ancestors a on n.id=a.parent_id where n.company_id=p_company_id
   )
   select 1 from ancestors a
   where exists(select 1 from public.iam_assignments x where x.company_id=p_company_id and x.user_id=p_user_id and x.org_node_id=a.id and x.is_active and (x.valid_until is null or x.valid_until>=current_date))
   or exists(select 1 from public.iam_user_personnel_links l join public.iam_assignments x on x.company_id=l.company_id and x.personnel_id=l.personnel_id where l.company_id=p_company_id and l.user_id=p_user_id and x.org_node_id=a.id and x.is_active and (x.valid_until is null or x.valid_until>=current_date))
  )
 );
$$;
revoke all on function private.iam_user_has_org_scope_for_user(uuid,uuid,uuid) from public,anon;
grant execute on function private.iam_user_has_org_scope_for_user(uuid,uuid,uuid) to authenticated,service_role;

create or replace function private.iam_user_has_permission_for_node(p_company_id uuid,p_user_id uuid,p_module_keys text[],p_action_key text,p_node_id uuid default null)
returns boolean language plpgsql stable security definer set search_path=''
as $$
declare k text;
begin
 if exists(select 1 from public.company_members m where m.company_id=p_company_id and m.user_id=p_user_id and m.is_active and m.role='owner') then return true; end if;
 if not exists(select 1 from public.company_members m where m.company_id=p_company_id and m.user_id=p_user_id and m.is_active) then return false; end if;
 foreach k in array p_module_keys loop
  if exists(select 1 from public.iam_user_permissions up where up.company_id=p_company_id and up.user_id=p_user_id and up.module_key=k and up.action_key=p_action_key and not up.is_allowed
    and (up.org_node_id is null or (p_node_id is null and private.iam_user_has_assignment_within(p_company_id,p_user_id,up.org_node_id))
      or (p_node_id is not null and exists(with recursive a(id,parent_id) as (select n.id,n.parent_id from public.iam_org_nodes n where n.company_id=p_company_id and n.id=p_node_id union all select n.id,n.parent_id from public.iam_org_nodes n join a on n.id=a.parent_id where n.company_id=p_company_id) select 1 from a where id=up.org_node_id) and private.iam_user_has_org_scope_for_user(p_company_id,p_user_id,p_node_id)))) then return false; end if;
  if exists(select 1 from public.iam_user_roles ur join public.iam_role_permissions rp on rp.company_id=ur.company_id and rp.role_id=ur.role_id
    where ur.company_id=p_company_id and ur.user_id=p_user_id and rp.module_key=k and rp.action_key=p_action_key and not rp.is_allowed
    and (rp.org_node_id is null or (p_node_id is null and private.iam_user_has_assignment_within(p_company_id,p_user_id,rp.org_node_id))
      or (p_node_id is not null and exists(with recursive a(id,parent_id) as (select n.id,n.parent_id from public.iam_org_nodes n where n.company_id=p_company_id and n.id=p_node_id union all select n.id,n.parent_id from public.iam_org_nodes n join a on n.id=a.parent_id where n.company_id=p_company_id) select 1 from a where id=rp.org_node_id) and private.iam_user_has_org_scope_for_user(p_company_id,p_user_id,p_node_id)))) then return false; end if;
  if exists(select 1 from public.iam_user_permissions up where up.company_id=p_company_id and up.user_id=p_user_id and up.module_key=k and up.action_key=p_action_key and up.is_allowed
    and (up.org_node_id is null or (p_node_id is null and private.iam_user_has_assignment_within(p_company_id,p_user_id,up.org_node_id))
      or (p_node_id is not null and exists(with recursive a(id,parent_id) as (select n.id,n.parent_id from public.iam_org_nodes n where n.company_id=p_company_id and n.id=p_node_id union all select n.id,n.parent_id from public.iam_org_nodes n join a on n.id=a.parent_id where n.company_id=p_company_id) select 1 from a where id=up.org_node_id) and private.iam_user_has_org_scope_for_user(p_company_id,p_user_id,p_node_id)))) then return true; end if;
  if exists(select 1 from public.iam_user_roles ur join public.iam_role_permissions rp on rp.company_id=ur.company_id and rp.role_id=ur.role_id
    where ur.company_id=p_company_id and ur.user_id=p_user_id and rp.module_key=k and rp.action_key=p_action_key and rp.is_allowed
    and (rp.org_node_id is null or (p_node_id is null and private.iam_user_has_assignment_within(p_company_id,p_user_id,rp.org_node_id))
      or (p_node_id is not null and exists(with recursive a(id,parent_id) as (select n.id,n.parent_id from public.iam_org_nodes n where n.company_id=p_company_id and n.id=p_node_id union all select n.id,n.parent_id from public.iam_org_nodes n join a on n.id=a.parent_id where n.company_id=p_company_id) select 1 from a where id=rp.org_node_id) and private.iam_user_has_org_scope_for_user(p_company_id,p_user_id,p_node_id)))) then return true; end if;
 end loop;
 return false;
end;
$$;
revoke all on function private.iam_user_has_permission_for_node(uuid,uuid,text[],text,uuid) from public,anon;
grant execute on function private.iam_user_has_permission_for_node(uuid,uuid,text[],text,uuid) to authenticated,service_role;

create or replace function private.list_engineering_assigned_staff(p_company_id uuid)
returns table(id uuid,matricule text,nom text,prenom text,fonction text,service text,role text,actif boolean,toutes_unites boolean,units text[])
language plpgsql security definer set search_path=''
as $$
begin
 if auth.uid() is null or not exists(select 1 from public.company_members cm where cm.company_id=p_company_id and cm.user_id=auth.uid() and cm.is_active) then
  raise exception 'Accès refusé' using errcode='42501';
 end if;
 if not private.has_module_permission(p_company_id,array['engPeople','engDashboard','engBreakdowns','engBreakdownList','engStats','engPm','engOperating','engParts','engRequests','engSop','engSettings'],'view') then
  raise exception 'Permission Engineering requise' using errcode='42501';
 end if;
 if not private.has_any_scope_permission(p_company_id,'view') then
  raise exception 'Aucune unité ou périmètre actif affecté' using errcode='42501';
 end if;
 return query
 select p.id,p.employee_number,p.last_name,p.first_name,p.job_title,p.legacy_service_label,
  coalesce((select string_agg(distinct r.role_key,', ' order by r.role_key) from public.iam_user_personnel_links l join public.iam_user_roles ur on ur.company_id=l.company_id and ur.user_id=l.user_id join public.iam_roles r on r.company_id=ur.company_id and r.id=ur.role_id where l.company_id=p.company_id and l.personnel_id=p.id),'personnel')::text,
  true,false,
  coalesce((select array_agg(distinct n.name order by n.name) from public.iam_assignments a join public.iam_org_nodes n on n.company_id=a.company_id and n.id=a.org_node_id where a.company_id=p.company_id and a.personnel_id=p.id and a.is_active and (a.valid_until is null or a.valid_until>=current_date) and private.iam_user_has_org_scope(p.company_id,n.id)),array[]::text[])
 from public.iam_personnel p
 where p.company_id=p_company_id and p.employment_status='active'
 and (
  exists(select 1 from public.company_members cm where cm.company_id=p_company_id and cm.user_id=auth.uid() and cm.is_active and cm.role='owner')
  or exists(select 1 from public.iam_assignments a where a.company_id=p.company_id and a.personnel_id=p.id and a.is_active and (a.valid_until is null or a.valid_until>=current_date) and private.iam_user_has_org_scope(p.company_id,a.org_node_id))
  or exists(select 1 from public.iam_user_personnel_links l join public.iam_assignments a on a.company_id=l.company_id and a.user_id=l.user_id where l.company_id=p.company_id and l.personnel_id=p.id and a.is_active and (a.valid_until is null or a.valid_until>=current_date) and private.iam_user_has_org_scope(p.company_id,a.org_node_id))
 )
 order by p.last_name,p.first_name;
end;
$$;

create or replace function private.list_spare_part_requester_scopes(p_company_id uuid)
returns table(user_id uuid,job_title text,scope_type text,scope_id uuid,can_approve boolean)
language plpgsql security definer set search_path=''
as $$
begin
 if auth.uid() is null or not private.has_company_access(p_company_id) then raise exception 'Accès refusé' using errcode='42501'; end if;
 return query
 select a.user_id,coalesce(p.job_title,''),n.node_type,n.id,
  private.iam_user_has_permission_for_node(p_company_id,a.user_id,array['requests','spareParts','engRequests'],'approve',n.id)
 from public.iam_assignments a
 join public.company_members cm on cm.company_id=a.company_id and cm.user_id=a.user_id and cm.is_active
 join public.iam_org_nodes n on n.company_id=a.company_id and n.id=a.org_node_id
 left join public.iam_user_personnel_links l on l.company_id=a.company_id and l.user_id=a.user_id
 left join public.iam_personnel p on p.company_id=l.company_id and p.id=l.personnel_id
 where a.company_id=p_company_id and a.user_id is not null and a.is_active and (a.valid_until is null or a.valid_until>=current_date)
 and (a.user_id=auth.uid() or exists(select 1 from public.company_members owner_m where owner_m.company_id=p_company_id and owner_m.user_id=auth.uid() and owner_m.is_active and owner_m.role='owner'));
end;
$$;

create or replace function private.save_warehouse_configuration(
 p_company_id uuid,p_warehouse_id uuid,p_service_ids uuid[] default '{}'::uuid[],p_unit_ids uuid[] default '{}'::uuid[],p_user_ids uuid[] default '{}'::uuid[]
)
returns void language plpgsql security definer set search_path=''
as $$
begin
 if not private.iam_has_permission(p_company_id,'iam.assignments','assign',null) then raise exception 'Permission IAM assignments.assign requise' using errcode='42501'; end if;
 if not exists(select 1 from public.warehouses where id=p_warehouse_id and company_id=p_company_id) then raise exception 'Entrepôt introuvable'; end if;
 if exists(select 1 from unnest(coalesce(p_service_ids,'{}'::uuid[])) x(id) where not exists(select 1 from public.iam_org_nodes n where n.id=x.id and n.company_id=p_company_id and n.node_type='service')) then raise exception 'Service invalide'; end if;
 if exists(select 1 from unnest(coalesce(p_unit_ids,'{}'::uuid[])) x(id) where not exists(select 1 from public.iam_org_nodes n where n.id=x.id and n.company_id=p_company_id and n.node_type='unit')) then raise exception 'Unité invalide'; end if;
 if exists(select 1 from unnest(coalesce(p_user_ids,'{}'::uuid[])) x(id) where not exists(select 1 from public.company_members cm where cm.company_id=p_company_id and cm.user_id=x.id)) then raise exception 'Utilisateur invalide'; end if;
 delete from public.warehouse_service_assignments where company_id=p_company_id and warehouse_id=p_warehouse_id;
 insert into public.warehouse_service_assignments(company_id,warehouse_id,service_id,org_node_id)
 select p_company_id,p_warehouse_id,x,x from unnest(coalesce(p_service_ids,'{}'::uuid[])) x;
 delete from public.warehouse_unit_assignments where company_id=p_company_id and warehouse_id=p_warehouse_id;
 insert into public.warehouse_unit_assignments(company_id,warehouse_id,unit_id,org_node_id)
 select p_company_id,p_warehouse_id,x,x from unnest(coalesce(p_unit_ids,'{}'::uuid[])) x;
 delete from public.iam_warehouse_access where company_id=p_company_id and warehouse_id=p_warehouse_id and not (user_id=any(coalesce(p_user_ids,'{}'::uuid[])));
 insert into public.iam_warehouse_access(company_id,warehouse_id,user_id,can_view,can_issue,created_by)
 select p_company_id,p_warehouse_id,cm.user_id,true,false,auth.uid()
 from public.company_members cm
 where cm.company_id=p_company_id and cm.user_id=any(coalesce(p_user_ids,'{}'::uuid[])) and cm.is_active
 on conflict(company_id,warehouse_id,user_id) do update set can_view=true,updated_at=now();
end;
$$;

-- Replace the old recipient selector inside the transactional spare-part issue workflow.
do $$
declare
 v_def text;
 v_start integer;
 v_end integer;
 v_new text := $new$
  FOR v_recipient IN
      SELECT DISTINCT cm.user_id
      FROM public.company_members cm
      WHERE cm.company_id=p_company_id
        AND cm.is_active
        AND cm.user_id NOT IN (auth.uid(),v_req.requested_by)
        AND (
          (
            v_req.org_node_id IS NOT NULL
            AND private.iam_user_has_org_scope_for_user(p_company_id,cm.user_id,v_req.org_node_id)
            AND private.iam_user_has_permission_for_node(p_company_id,cm.user_id,ARRAY['requests','spareParts','engRequests'],'create',v_req.org_node_id)
          )
          OR EXISTS (
            SELECT 1
            FROM public.spare_part_request_items i
            JOIN public.iam_warehouse_access wa
              ON wa.company_id=i.company_id AND wa.warehouse_id=i.warehouse_id
            WHERE i.company_id=p_company_id AND i.request_id=p_request_id
              AND wa.user_id=cm.user_id AND wa.can_issue
              AND private.iam_user_has_permission_for_node(p_company_id,cm.user_id,ARRAY['requests','spareParts','engRequests'],'create',v_req.org_node_id)
          )
        )
    LOOP
$new$;
begin
 v_def:=pg_get_functiondef('private.process_spare_part_request(uuid,uuid,text,text,jsonb)'::regprocedure);
 v_start:=strpos(v_def,'  FOR v_recipient IN');
 v_end:=v_start+strpos(substring(v_def from v_start),'    LOOP')-1;
 if v_start=0 or v_end=0 then raise exception 'Could not locate legacy recipient selector in process_spare_part_request'; end if;
 v_def:=substring(v_def from 1 for v_start-1)||v_new||substring(v_def from v_end+length('    LOOP'));
 execute v_def;
end $$;
