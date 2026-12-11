create or replace function private.list_company_users_with_names(p_company_id uuid)
returns table(user_id uuid,email text,full_name text,role text,is_active boolean,created_at timestamptz,can_manage boolean)
language plpgsql security definer set search_path=''
as $$
declare
 caller_role text;
 caller_is_owner boolean;
 caller_can_view_all boolean;
 caller_can_edit boolean;
 caller_is_project_lead boolean;
begin
 if auth.uid() is null then raise exception 'Not authorized' using errcode='42501'; end if;
 select cm.role into caller_role from public.company_members cm
 where cm.company_id=p_company_id and cm.user_id=auth.uid() and cm.is_active;
 if caller_role is null then raise exception 'Not authorized' using errcode='42501'; end if;
 caller_is_owner:=caller_role='owner';
 caller_can_view_all:=caller_is_owner or private.iam_has_permission(p_company_id,'iam.users','view',null);
 caller_can_edit:=caller_is_owner or private.iam_has_permission(p_company_id,'iam.users','edit',null) or private.iam_has_permission(p_company_id,'iam.users','manage',null);
 caller_is_project_lead:=exists(
  select 1 from public.iam_user_roles ur join public.iam_roles r on r.company_id=ur.company_id and r.id=ur.role_id
  where ur.company_id=p_company_id and ur.user_id=auth.uid() and r.role_key='project_responsible'
 ) and exists(select 1 from public.projects p where p.company_id=p_company_id and (p.project_manager_id=auth.uid() or p.responsible_user_id=auth.uid()));
 if not caller_can_view_all and not caller_is_project_lead and not exists(select 1 from public.iam_reporting_lines rl where rl.company_id=p_company_id and rl.manager_user_id=auth.uid()) then
  raise exception 'Not authorized' using errcode='42501';
 end if;
 return query
 select cm.user_id,au.email::text,
  coalesce(nullif(trim(up.display_name),''),nullif(trim(au.raw_user_meta_data->>'full_name'),''),nullif(trim(au.raw_user_meta_data->>'name'),''),'Utilisateur')::text,
  coalesce(primary_role.role_key,cm.role)::text,cm.is_active,cm.created_at,
  (caller_can_edit or exists(select 1 from public.iam_reporting_lines rl where rl.company_id=p_company_id and rl.manager_user_id=auth.uid() and rl.user_id=cm.user_id)) as can_manage
 from public.company_members cm
 join auth.users au on au.id=cm.user_id
 left join public.iam_user_profiles up on up.company_id=cm.company_id and up.user_id=cm.user_id
 left join lateral (
  select r.role_key from public.iam_user_roles ur
  join public.iam_roles r on r.company_id=ur.company_id and r.id=ur.role_id
  where ur.company_id=cm.company_id and ur.user_id=cm.user_id
  order by ur.is_primary desc,r.sort_order desc limit 1
 ) primary_role on true
 where cm.company_id=p_company_id
  and (
   caller_can_view_all
   or exists(select 1 from public.iam_reporting_lines rl where rl.company_id=p_company_id and rl.manager_user_id=auth.uid() and rl.user_id=cm.user_id)
   or (caller_is_project_lead and exists(
    select 1 from public.project_team_members ptm join public.projects p on p.company_id=ptm.company_id and p.id=ptm.project_id
    where ptm.company_id=p_company_id and ptm.user_id=cm.user_id and (p.project_manager_id=auth.uid() or p.responsible_user_id=auth.uid())
   ))
  )
 order by cm.created_at desc;
end;
$$;
revoke all on function private.list_company_users_with_names(uuid) from public,anon;
grant execute on function private.list_company_users_with_names(uuid) to authenticated,service_role;
