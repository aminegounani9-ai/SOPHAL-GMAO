create or replace function private.iam_is_owner(p_company_id uuid,p_user_id uuid)
returns boolean language sql stable security definer set search_path=''
as $$
 select exists(
  select 1 from public.company_members m
  join public.iam_user_roles ur on ur.company_id=m.company_id and ur.user_id=m.user_id
  join public.iam_roles r on r.company_id=ur.company_id and r.id=ur.role_id
  where m.company_id=p_company_id and m.user_id=p_user_id and m.is_active and r.role_key='owner'
 )
$$;
revoke all on function private.iam_is_owner(uuid,uuid) from public,anon,authenticated;

create or replace function private.has_company_access(_company_id uuid,_roles text[] default null)
returns boolean language sql stable security definer set search_path=''
as $$
 select exists(
  select 1 from public.company_members m
  where m.company_id=_company_id and m.user_id=(select auth.uid()) and m.is_active
   and (_roles is null or exists(
    select 1 from public.iam_user_roles ur join public.iam_roles r on r.company_id=ur.company_id and r.id=ur.role_id
    where ur.company_id=m.company_id and ur.user_id=m.user_id and r.role_key=any(_roles)
   ))
 )
$$;
create or replace function private.has_company_role(p_company_id uuid,p_roles text[])
returns boolean language sql stable security definer set search_path=''
as $$
 select exists(
  select 1 from public.company_members m
  join public.iam_user_roles ur on ur.company_id=m.company_id and ur.user_id=m.user_id
  join public.iam_roles r on r.company_id=ur.company_id and r.id=ur.role_id
  where m.company_id=p_company_id and m.user_id=(select auth.uid()) and m.is_active and r.role_key=any(p_roles)
 )
$$;

do $$
declare v_def text;v_old text;v_new text;
begin
 v_def:=pg_get_functiondef('private.iam_has_permission(uuid,text,text,uuid)'::regprocedure);
 v_old:=$old$if exists(select 1 from public.company_members m where m.company_id=p_company_id and m.user_id=actor and m.is_active and m.role='owner') then return true; end if;$old$;
 v_new:=$new$if private.iam_is_owner(p_company_id,actor) then return true; end if;$new$;
 if position(v_old in v_def)=0 then raise exception 'iam_has_permission owner clause not found';end if;
 execute replace(v_def,v_old,v_new);

 v_def:=pg_get_functiondef('private.iam_user_can_view_org_node(uuid,uuid)'::regprocedure);
 v_old:=$old$select exists(select 1 from public.company_members m where m.company_id=p_company_id and m.user_id=(select auth.uid()) and m.is_active and m.role='owner')$old$;
 v_new:=$new$select private.iam_is_owner(p_company_id,(select auth.uid()))$new$;
 if position(v_old in v_def)=0 then raise exception 'iam_user_can_view_org_node owner clause not found';end if;
 execute replace(v_def,v_old,v_new);

 v_def:=pg_get_functiondef('private.iam_user_has_org_scope_for_user(uuid,uuid,uuid)'::regprocedure);
 v_old:=$old$select exists(select 1 from public.company_members m where m.company_id=p_company_id and m.user_id=p_user_id and m.is_active and m.role='owner')$old$;
 v_new:=$new$select private.iam_is_owner(p_company_id,p_user_id)$new$;
 if position(v_old in v_def)=0 then raise exception 'iam_user_has_org_scope_for_user owner clause not found';end if;
 execute replace(v_def,v_old,v_new);
end $$;

create or replace function private.protect_company_owner_membership()
returns trigger language plpgsql security definer set search_path=''
as $$
begin
 if tg_op='DELETE' then
  if private.iam_is_owner(old.company_id,old.user_id) then raise exception 'Owner membership is protected and cannot be deleted' using errcode='42501';end if;
  return old;
 end if;
 if private.iam_is_owner(old.company_id,old.user_id) and new.is_active is distinct from old.is_active then
  raise exception 'Owner activation status is protected' using errcode='42501';
 end if;
 return new;
end;
$$;
revoke all on function private.protect_company_owner_membership() from public,anon,authenticated;

create or replace function private.list_company_users_with_names(p_company_id uuid)
returns table(user_id uuid,email text,full_name text,role text,is_active boolean,created_at timestamptz,can_manage boolean)
language plpgsql security definer set search_path=''
as $$
declare caller_is_owner boolean;caller_can_view_all boolean;caller_can_edit boolean;caller_is_project_lead boolean;
begin
 if auth.uid() is null then raise exception 'Not authorized' using errcode='42501'; end if;
 if not exists(select 1 from public.company_members cm where cm.company_id=p_company_id and cm.user_id=auth.uid() and cm.is_active) then raise exception 'Not authorized' using errcode='42501'; end if;
 caller_is_owner:=private.iam_is_owner(p_company_id,auth.uid());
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
  coalesce(primary_role.role_key,'read_only')::text,cm.is_active,cm.created_at,
  (caller_can_edit or exists(select 1 from public.iam_reporting_lines rl where rl.company_id=p_company_id and rl.manager_user_id=auth.uid() and rl.user_id=cm.user_id)) as can_manage
 from public.company_members cm join auth.users au on au.id=cm.user_id
 left join public.iam_user_profiles up on up.company_id=cm.company_id and up.user_id=cm.user_id
 left join lateral(
  select r.role_key from public.iam_user_roles ur join public.iam_roles r on r.company_id=ur.company_id and r.id=ur.role_id
  where ur.company_id=cm.company_id and ur.user_id=cm.user_id order by ur.is_primary desc,r.sort_order desc limit 1
 ) primary_role on true
 where cm.company_id=p_company_id and (
  caller_can_view_all
  or exists(select 1 from public.iam_reporting_lines rl where rl.company_id=p_company_id and rl.manager_user_id=auth.uid() and rl.user_id=cm.user_id)
  or (caller_is_project_lead and exists(select 1 from public.project_team_members ptm join public.projects p on p.company_id=ptm.company_id and p.id=ptm.project_id where ptm.company_id=p_company_id and ptm.user_id=cm.user_id and (p.project_manager_id=auth.uid() or p.responsible_user_id=auth.uid())))
 ) order by cm.created_at desc;
end;
$$;
revoke all on function private.list_company_users_with_names(uuid) from public,anon;
grant execute on function private.list_company_users_with_names(uuid) to authenticated,service_role;

-- Membership RLS is now role-independent and delegates authorization to IAM permissions.
drop policy if exists members_delete_admin on public.company_members;
drop policy if exists members_insert_owner_bootstrap_or_admin on public.company_members;
drop policy if exists members_select_self_admin_or_team on public.company_members;
drop policy if exists members_update_admin on public.company_members;

create policy members_delete_iam on public.company_members for delete to authenticated
using(user_id<>(select auth.uid()) and not private.iam_is_owner(company_id,user_id) and private.iam_has_permission(company_id,'iam.users','delete',null));

create policy members_insert_iam on public.company_members for insert to authenticated
with check(
 (user_id=(select auth.uid()) and exists(select 1 from public.companies c where c.id=company_members.company_id and c.created_by=(select auth.uid())))
 or private.iam_has_permission(company_id,'iam.users','create',null)
);

create policy members_select_iam on public.company_members for select to authenticated
using(user_id=(select auth.uid()) or private.iam_has_permission(company_id,'iam.users','view',null) or private.iam_has_permission(company_id,'iam.users','manage',null));

create policy members_update_iam on public.company_members for update to authenticated
using(user_id<>(select auth.uid()) and not private.iam_is_owner(company_id,user_id) and (private.iam_has_permission(company_id,'iam.users','edit',null) or private.iam_has_permission(company_id,'iam.users','approve',null)))
with check(user_id<>(select auth.uid()) and not private.iam_is_owner(company_id,user_id) and (private.iam_has_permission(company_id,'iam.users','edit',null) or private.iam_has_permission(company_id,'iam.users','approve',null)));
