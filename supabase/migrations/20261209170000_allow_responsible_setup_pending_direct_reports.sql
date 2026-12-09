-- Allow responsible users to configure permissions for pending direct reports.
-- Pending accounts remain blocked from sign-in until the owner/admin approves them.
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
    select 1
    from public.company_members manager
    join public.company_members target
      on target.company_id=manager.company_id
     and target.reports_to_user_id=manager.user_id
     and target.user_id=_target_user_id
    join public.user_scope_assignments own_scope
      on own_scope.company_id=manager.company_id
     and own_scope.user_id=manager.user_id
     and own_scope.scope_type=_scope_type
     and own_scope.scope_id=_scope_id
    where manager.company_id=_company_id
      and manager.user_id=(select auth.uid())
      and manager.is_active
      and (
        (manager.role='director' and target.role=any(array['manager','supervisor','shift_leader','project_responsible','warehouse','technician','viewer','staff']::text[]))
        or (manager.role='manager' and target.role=any(array['supervisor','shift_leader','project_responsible','warehouse','technician','viewer','staff']::text[]))
        or (manager.role='supervisor' and target.role=any(array['shift_leader','technician','viewer','staff']::text[]))
        or (manager.role='shift_leader' and target.role=any(array['technician','viewer','staff']::text[]))
      )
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

drop policy if exists user_scope_assignments_delegate_delete on public.user_scope_assignments;
create policy user_scope_assignments_delegate_delete
on public.user_scope_assignments
for delete to authenticated
using (
  private.has_company_access(company_id,array['owner','admin'])
  or exists(
    select 1
    from public.company_members manager
    join public.company_members target
      on target.company_id=manager.company_id
     and target.reports_to_user_id=manager.user_id
     and target.user_id=user_scope_assignments.user_id
    join public.user_scope_assignments own_scope
      on own_scope.company_id=manager.company_id
     and own_scope.user_id=manager.user_id
     and own_scope.scope_type=user_scope_assignments.scope_type
     and own_scope.scope_id=user_scope_assignments.scope_id
     and own_scope.can_view
    where manager.company_id=user_scope_assignments.company_id
      and manager.user_id=(select auth.uid())
      and manager.is_active
      and (
        (manager.role='director' and target.role=any(array['manager','supervisor','shift_leader','project_responsible','warehouse','technician','viewer','staff']::text[]))
        or (manager.role='manager' and target.role=any(array['supervisor','shift_leader','project_responsible','warehouse','technician','viewer','staff']::text[]))
        or (manager.role='supervisor' and target.role=any(array['shift_leader','technician','viewer','staff']::text[]))
        or (manager.role='shift_leader' and target.role=any(array['technician','viewer','staff']::text[]))
      )
  )
);

drop policy if exists user_scope_assignments_direct_responsible_read on public.user_scope_assignments;
create policy user_scope_assignments_direct_responsible_read
on public.user_scope_assignments
for select to authenticated
using (
  user_id=(select auth.uid())
  or private.has_company_access(company_id,array['owner','admin'])
  or exists(
    select 1
    from public.company_members manager
    join public.company_members target
      on target.company_id=manager.company_id
     and target.reports_to_user_id=manager.user_id
     and target.user_id=user_scope_assignments.user_id
    join public.user_scope_assignments own_scope
      on own_scope.company_id=manager.company_id
     and own_scope.user_id=manager.user_id
     and own_scope.scope_type=user_scope_assignments.scope_type
     and own_scope.scope_id=user_scope_assignments.scope_id
     and own_scope.can_view
    where manager.company_id=user_scope_assignments.company_id
      and manager.user_id=(select auth.uid())
      and manager.is_active
      and (
        (manager.role='director' and target.role=any(array['manager','supervisor','shift_leader','project_responsible','warehouse','technician','viewer','staff']::text[]))
        or (manager.role='manager' and target.role=any(array['supervisor','shift_leader','project_responsible','warehouse','technician','viewer','staff']::text[]))
        or (manager.role='supervisor' and target.role=any(array['shift_leader','technician','viewer','staff']::text[]))
        or (manager.role='shift_leader' and target.role=any(array['technician','viewer','staff']::text[]))
      )
  )
);
