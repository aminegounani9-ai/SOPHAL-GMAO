create or replace function private.iam_is_owner(p_company_id uuid,p_user_id uuid)
returns boolean language sql stable security definer set search_path=''
as $$
 select exists(
  select 1 from public.iam_user_roles ur
  join public.iam_roles r on r.company_id=ur.company_id and r.id=ur.role_id
  where ur.company_id=p_company_id and ur.user_id=p_user_id and r.role_key='owner'
 )
$$;
revoke all on function private.iam_is_owner(uuid,uuid) from public,anon,authenticated;

create or replace function private.iam_is_active_owner(p_company_id uuid,p_user_id uuid)
returns boolean language sql stable security definer set search_path=''
as $$
 select exists(
  select 1 from public.company_members m
  join public.iam_user_roles ur on ur.company_id=m.company_id and ur.user_id=m.user_id
  join public.iam_roles r on r.company_id=ur.company_id and r.id=ur.role_id
  where m.company_id=p_company_id and m.user_id=p_user_id and m.is_active and r.role_key='owner'
 )
$$;
revoke all on function private.iam_is_active_owner(uuid,uuid) from public,anon,authenticated;

do $$
declare f record;v_def text;v_new text;
begin
 for f in select n.nspname,p.proname,pg_get_function_identity_arguments(p.oid) args,p.oid
  from pg_proc p join pg_namespace n on n.oid=p.pronamespace
  where n.nspname='private' and p.proname in (
   'iam_has_permission','iam_user_can_view_org_node','iam_user_has_org_scope_for_user',
   'iam_user_has_org_scope','iam_user_has_permission_for_node','can_access_product',
   'has_any_scope_permission','list_engineering_assigned_staff','list_spare_part_requester_scopes',
   'list_company_users','list_company_users_with_names'
  )
 loop
  v_def:=pg_get_functiondef(f.oid);
  v_new:=replace(v_def,'private.iam_is_owner(','private.iam_is_active_owner(');
  if v_new<>v_def then execute v_new;end if;
 end loop;
end $$;
