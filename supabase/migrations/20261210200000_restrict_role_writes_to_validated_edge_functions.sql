-- Role writes are performed only by the validated service-role Edge Functions.
-- Signed-in users can read their own roles and eligible direct-report roles.
drop policy if exists user_role_assignments_insert on public.user_role_assignments;
drop policy if exists user_role_assignments_update on public.user_role_assignments;
drop policy if exists user_role_assignments_delete on public.user_role_assignments;
revoke insert,update,delete on public.user_role_assignments from public,anon,authenticated;
grant select on public.user_role_assignments to authenticated;
grant select,insert,update,delete on public.user_role_assignments to service_role;

create or replace function private.can_view_user_role_assignments(_company_id uuid,_target_user_id uuid)
returns boolean
language sql stable security definer set search_path=''
as $function$
 select (select auth.uid())=_target_user_id
  or private.has_company_access(_company_id,array['owner','admin'])
  or exists(
   select 1 from public.company_members manager
   join public.company_members target on target.company_id=manager.company_id
    and target.user_id=_target_user_id and target.reports_to_user_id=manager.user_id
   where manager.company_id=_company_id and manager.user_id=(select auth.uid())
    and manager.is_active
    and private.user_role_rank(_company_id,manager.user_id)>=60
    and private.user_role_rank(_company_id,target.user_id)<private.user_role_rank(_company_id,manager.user_id)
  );
$function$;
