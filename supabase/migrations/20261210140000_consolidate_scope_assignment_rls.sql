-- Consolidate scope-assignment policies now that the delegation helper covers admins and direct managers.
drop policy if exists user_scope_assignments_admin_insert on public.user_scope_assignments;
drop policy if exists user_scope_assignments_admin_update on public.user_scope_assignments;
drop policy if exists user_scope_assignments_admin_delete on public.user_scope_assignments;
drop policy if exists user_scope_assignments_self_or_admin_read on public.user_scope_assignments;
drop policy if exists user_scope_assignments_direct_responsible_read on public.user_scope_assignments;

create policy user_scope_assignments_read_self_or_delegated
on public.user_scope_assignments for select to authenticated
using (
 user_id=(select auth.uid())
 or private.can_delegate_user_scope_assignment(
  company_id,user_id,scope_type,scope_id,can_view,can_create,can_edit,can_delete,
  can_approve,can_issue,can_receive,can_transfer,can_inventory,
  projects_can_view,projects_can_create,projects_can_edit,projects_can_delete,projects_can_approve
 )
);
