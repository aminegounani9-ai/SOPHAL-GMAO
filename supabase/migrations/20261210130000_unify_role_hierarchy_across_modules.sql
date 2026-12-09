-- Shared role ranking and delegation rules across Engineering and Stock Pro.
create or replace function private.role_rank(_role_key text)
returns integer
language sql immutable set search_path=''
as $function$
 select case _role_key
  when 'owner' then 100 when 'admin' then 100 when 'director' then 90
  when 'manager' then 80 when 'supervisor' then 70
  when 'warehouse_manager' then 65 when 'production_supervisor' then 65
  when 'shift_leader' then 60
  when 'maintenance_planner' then 45 when 'reliability_engineer' then 45
  when 'technician' then 40 when 'warehouse' then 40
  when 'storekeeper' then 35 when 'stock_controller' then 35
  when 'procurement_officer' then 35 when 'quality_officer' then 35
  when 'project_responsible' then 35 when 'civil_work_technician' then 30
  when 'helper' then 20 when 'viewer_auditor' then 10 when 'viewer' then 10
  when 'staff' then 10 when 'sales' then 10 when 'document_controller' then 10
  else 0 end;
$function$;

create or replace function private.user_role_rank(_company_id uuid,_user_id uuid)
returns integer
language sql stable security definer set search_path=''
as $function$
 select greatest(
  coalesce((select private.role_rank(m.role) from public.company_members m
    where m.company_id=_company_id and m.user_id=_user_id),0),
  coalesce((select max(private.role_rank(a.role_key)) from public.user_role_assignments a
    where a.company_id=_company_id and a.user_id=_user_id),0)
 );
$function$;

revoke all on function private.role_rank(text) from public;
revoke all on function private.user_role_rank(uuid,uuid) from public;
grant execute on function private.role_rank(text) to authenticated;
grant execute on function private.user_role_rank(uuid,uuid) to authenticated;

create or replace function private.can_manage_user_role_assignment(
 _company_id uuid,_target_user_id uuid,_role_key text
)
returns boolean
language sql stable security definer set search_path=''
as $function$
 select private.has_company_access(_company_id,array['owner','admin'])
 or exists(
  select 1 from public.company_members manager
  join public.company_members target on target.company_id=manager.company_id
   and target.user_id=_target_user_id and target.reports_to_user_id=manager.user_id
  where manager.company_id=_company_id and manager.user_id=(select auth.uid())
   and manager.is_active and manager.user_id<>_target_user_id
   and private.user_role_rank(_company_id,manager.user_id)>=60
   and private.user_role_rank(_company_id,target.user_id)<private.user_role_rank(_company_id,manager.user_id)
   and private.role_rank(_role_key)<private.user_role_rank(_company_id,manager.user_id)
   and _role_key<>'owner'
 );
$function$;

create or replace function private.can_delegate_user_scope_assignment(
 _company_id uuid,_target_user_id uuid,_scope_type text,_scope_id uuid,
 _can_view boolean,_can_create boolean,_can_edit boolean,_can_delete boolean,
 _can_approve boolean,_can_issue boolean,_can_receive boolean,_can_transfer boolean,
 _can_inventory boolean,_projects_can_view boolean,_projects_can_create boolean,
 _projects_can_edit boolean,_projects_can_delete boolean,_projects_can_approve boolean
)
returns boolean
language sql stable security definer set search_path=''
as $function$
 select private.has_company_access(_company_id,array['owner','admin'])
 or exists(
  select 1 from public.company_members manager
  join public.company_members target on target.company_id=manager.company_id
   and target.user_id=_target_user_id and target.reports_to_user_id=manager.user_id
  join public.user_scope_assignments own_scope on own_scope.company_id=manager.company_id
   and own_scope.user_id=manager.user_id and own_scope.scope_type=_scope_type
   and own_scope.scope_id=_scope_id
  where manager.company_id=_company_id and manager.user_id=(select auth.uid())
   and manager.is_active and manager.user_id<>_target_user_id
   and private.user_role_rank(_company_id,manager.user_id)>=60
   and private.user_role_rank(_company_id,target.user_id)<private.user_role_rank(_company_id,manager.user_id)
   and (not coalesce(_can_view,false) or own_scope.can_view)
   and (not coalesce(_can_create,false) or own_scope.can_create)
   and (not coalesce(_can_edit,false) or own_scope.can_edit)
   and (not coalesce(_can_delete,false) or own_scope.can_delete)
   and (not coalesce(_can_approve,false) or own_scope.can_approve)
   and (not coalesce(_can_issue,false) or own_scope.can_issue)
   and (not coalesce(_can_receive,false) or own_scope.can_receive)
   and (not coalesce(_can_transfer,false) or own_scope.can_transfer)
   and (not coalesce(_can_inventory,false) or own_scope.can_inventory)
   and (not coalesce(_projects_can_view,false) or coalesce(own_scope.projects_can_view,false))
   and (not coalesce(_projects_can_create,false) or coalesce(own_scope.projects_can_create,false))
   and (not coalesce(_projects_can_edit,false) or coalesce(own_scope.projects_can_edit,false))
   and (not coalesce(_projects_can_delete,false) or coalesce(own_scope.projects_can_delete,false))
   and (not coalesce(_projects_can_approve,false) or coalesce(own_scope.projects_can_approve,false))
 );
$function$;

create or replace function public.list_company_users_with_names(p_company_id uuid)
returns table(user_id uuid,email text,full_name text,role text,is_active boolean,created_at timestamptz,can_manage boolean)
language plpgsql security definer set search_path=''
as $function$
declare
 caller_role text;
 caller_roles text[];
 caller_rank integer;
 caller_is_admin boolean;
begin
 if auth.uid() is null then raise exception 'Not authorized' using errcode='42501'; end if;
 select cm.role into caller_role from public.company_members cm
 where cm.company_id=p_company_id and cm.user_id=auth.uid() and cm.is_active;
 if caller_role is null then raise exception 'Not authorized' using errcode='42501'; end if;

 select coalesce(array_agg(distinct roles.role_key),'{}'::text[]) into caller_roles
 from (
  select caller_role as role_key
  union all select ura.role_key from public.user_role_assignments ura
   where ura.company_id=p_company_id and ura.user_id=auth.uid()
 ) roles;
 caller_rank:=private.user_role_rank(p_company_id,auth.uid());
 caller_is_admin:=caller_role in ('owner','admin');

 if not caller_is_admin and caller_rank<60 and not (
  'project_responsible'=any(caller_roles) and exists(
   select 1 from public.projects p where p.company_id=p_company_id
    and (p.project_manager_id=auth.uid() or p.responsible_user_id=auth.uid())
  )
 ) then raise exception 'Not authorized' using errcode='42501'; end if;

 return query
 select cm.user_id,au.email::text,
  coalesce(nullif(trim(au.raw_user_meta_data->>'full_name'),''),nullif(trim(au.raw_user_meta_data->>'name'),''),'Utilisateur')::text,
  cm.role,cm.is_active,cm.created_at,
  (caller_is_admin or (cm.reports_to_user_id=auth.uid()
    and private.user_role_rank(p_company_id,cm.user_id)<caller_rank)) as can_manage
 from public.company_members cm join auth.users au on au.id=cm.user_id
 where cm.company_id=p_company_id and cm.user_id<>auth.uid()
  and (
   caller_is_admin
   or (cm.reports_to_user_id=auth.uid() and private.user_role_rank(p_company_id,cm.user_id)<caller_rank)
   or ('project_responsible'=any(caller_roles) and exists(
    select 1 from public.project_team_members ptm
    join public.projects p on p.company_id=ptm.company_id and p.id=ptm.project_id
    where ptm.company_id=p_company_id and ptm.user_id=cm.user_id
     and (p.project_manager_id=auth.uid() or p.responsible_user_id=auth.uid())
   ))
  )
 order by cm.created_at desc;
end;
$function$;
