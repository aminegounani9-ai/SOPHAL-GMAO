-- Keep the role-assignment RPC callable for authorized sessions, but run the public wrapper as invoker.
-- The private helper remains non-exposed and performs the validated privileged operation.
alter function public.iam_set_primary_role(uuid,uuid,uuid) security invoker;
revoke all on function public.iam_set_primary_role(uuid,uuid,uuid) from public,anon;
grant execute on function public.iam_set_primary_role(uuid,uuid,uuid) to authenticated,service_role;
grant execute on function private.iam_is_owner(uuid,uuid) to authenticated;

-- The broader activity-history policy already includes iam.history.view and iam.users.view.
-- Remove the narrower duplicate permissive policy without changing effective access.
drop policy if exists iam_history_select on public.iam_activity_history;
