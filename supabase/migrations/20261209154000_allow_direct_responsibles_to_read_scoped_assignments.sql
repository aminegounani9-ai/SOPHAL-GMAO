-- Let a responsible read only the assignments of their direct reports
-- for the exact scope they themselves can view.
drop policy if exists user_scope_assignments_direct_responsible_read on public.user_scope_assignments;
create policy user_scope_assignments_direct_responsible_read
on public.user_scope_assignments
for select to authenticated
using (
  user_id=(select auth.uid())
  or private.has_company_access(company_id,array['owner','admin'])
  or exists (
    select 1
    from public.company_members manager
    join public.company_members target
      on target.company_id=manager.company_id
     and target.reports_to_user_id=manager.user_id
     and target.user_id=user_scope_assignments.user_id
     and target.is_active
    join public.user_scope_assignments own_scope
      on own_scope.company_id=manager.company_id
     and own_scope.user_id=manager.user_id
     and own_scope.scope_type=user_scope_assignments.scope_type
     and own_scope.scope_id=user_scope_assignments.scope_id
     and own_scope.can_view
    where manager.company_id=user_scope_assignments.company_id
      and manager.user_id=(select auth.uid())
      and manager.is_active
      and manager.role=any(array['director','manager','supervisor','shift_leader']::text[])
  )
);
