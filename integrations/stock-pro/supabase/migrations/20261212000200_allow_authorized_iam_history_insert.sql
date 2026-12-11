-- Permit authenticated users with explicit IAM history, user-management,
-- or personnel-edit permission to append their own activity audit records.
-- Existing history rows remain untouched.
create policy iam_activity_history_insert_authorized
on public.iam_activity_history
for insert
to authenticated
with check (
  actor_user_id = (select auth.uid())
  and (
    private.iam_has_permission(company_id, 'iam.history', 'create', org_node_id)
    or private.iam_has_permission(company_id, 'iam.users', 'manage', org_node_id)
    or private.iam_has_permission(company_id, 'iam.personnel', 'edit', org_node_id)
  )
);
