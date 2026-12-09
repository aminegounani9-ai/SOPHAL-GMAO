create or replace function private.can_manage_user_role_assignment(
 _company_id uuid,_target_user_id uuid,_role_key text
)
returns boolean
language sql stable security definer set search_path=''
as $function$
 select _role_key<>'owner'
  and (
   (_role_key<>'admin' or exists(
     select 1 from public.company_members target
     where target.company_id=_company_id and target.user_id=_target_user_id and target.role='admin'
   ))
   and (
    private.has_company_access(_company_id,array['owner','admin'])
    or exists(
     select 1 from public.company_members manager
     join public.company_members target on target.company_id=manager.company_id
      and target.user_id=_target_user_id and target.reports_to_user_id=manager.user_id
     where manager.company_id=_company_id and manager.user_id=(select auth.uid())
      and manager.is_active and manager.user_id<>_target_user_id
      and private.user_role_rank(_company_id,manager.user_id)>=60
      and private.user_role_rank(_company_id,target.user_id)<private.user_role_rank(_company_id,manager.user_id)
      and private.role_rank(_role_key)<private.user_role_rank(_company_id,manager.user_id)
    )
   )
  );
$function$;
