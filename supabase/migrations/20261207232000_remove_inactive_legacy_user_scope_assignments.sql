-- User-authorized cleanup: remove old scope assignments only for inactive memberships.
-- Current active member assignments are preserved.
delete from public.user_scope_assignments usa
where usa.company_id='496c6d2b-df22-4859-af96-48196b0a39c3'
  and exists (
    select 1 from public.company_members cm
    where cm.company_id=usa.company_id
      and cm.user_id=usa.user_id
      and cm.is_active=false
  );
