-- Avoid per-row re-evaluation of auth.uid() in the warehouse self/admin read policy.
-- Policy semantics are unchanged; the scalar subquery lets PostgreSQL evaluate auth.uid() once per statement.
ALTER POLICY warehouse_user_access_self_or_admin_read
ON public.warehouse_user_access
USING (
  user_id = (SELECT auth.uid())
  OR private.has_company_access(company_id, ARRAY['owner'::text, 'admin'::text])
);
