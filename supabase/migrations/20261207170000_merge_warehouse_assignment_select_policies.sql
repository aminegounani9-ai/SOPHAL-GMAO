-- Preserve warehouse admin write access while consolidating overlapping SELECT policies.
-- No rows are changed; only RLS policy definitions are reorganized.

drop policy if exists warehouse_service_assignments_admin_all on public.warehouse_service_assignments;
drop policy if exists warehouse_service_assignments_scoped_read on public.warehouse_service_assignments;

create policy warehouse_service_assignments_read
on public.warehouse_service_assignments
for select to authenticated
using (
  private.has_company_access(company_id, array['owner'::text, 'admin'::text])
  or private.can_access_warehouse(company_id, warehouse_id, 'view'::text)
);

create policy warehouse_service_assignments_admin_insert
on public.warehouse_service_assignments
for insert to authenticated
with check (private.has_company_access(company_id, array['owner'::text, 'admin'::text]));

create policy warehouse_service_assignments_admin_update
on public.warehouse_service_assignments
for update to authenticated
using (private.has_company_access(company_id, array['owner'::text, 'admin'::text]))
with check (private.has_company_access(company_id, array['owner'::text, 'admin'::text]));

create policy warehouse_service_assignments_admin_delete
on public.warehouse_service_assignments
for delete to authenticated
using (private.has_company_access(company_id, array['owner'::text, 'admin'::text]));

drop policy if exists warehouse_unit_assignments_admin_all on public.warehouse_unit_assignments;
drop policy if exists warehouse_unit_assignments_scoped_read on public.warehouse_unit_assignments;

create policy warehouse_unit_assignments_read
on public.warehouse_unit_assignments
for select to authenticated
using (
  private.has_company_access(company_id, array['owner'::text, 'admin'::text])
  or private.can_access_warehouse(company_id, warehouse_id, 'view'::text)
);

create policy warehouse_unit_assignments_admin_insert
on public.warehouse_unit_assignments
for insert to authenticated
with check (private.has_company_access(company_id, array['owner'::text, 'admin'::text]));

create policy warehouse_unit_assignments_admin_update
on public.warehouse_unit_assignments
for update to authenticated
using (private.has_company_access(company_id, array['owner'::text, 'admin'::text]))
with check (private.has_company_access(company_id, array['owner'::text, 'admin'::text]));

create policy warehouse_unit_assignments_admin_delete
on public.warehouse_unit_assignments
for delete to authenticated
using (private.has_company_access(company_id, array['owner'::text, 'admin'::text]));

drop policy if exists warehouse_user_access_admin_write on public.warehouse_user_access;
drop policy if exists warehouse_user_access_self_or_admin_read on public.warehouse_user_access;

create policy warehouse_user_access_read
on public.warehouse_user_access
for select to authenticated
using (
  user_id = (select auth.uid())
  or private.has_company_access(company_id, array['owner'::text, 'admin'::text])
);

create policy warehouse_user_access_admin_insert
on public.warehouse_user_access
for insert to authenticated
with check (private.has_company_access(company_id, array['owner'::text, 'admin'::text]));

create policy warehouse_user_access_admin_update
on public.warehouse_user_access
for update to authenticated
using (private.has_company_access(company_id, array['owner'::text, 'admin'::text]))
with check (private.has_company_access(company_id, array['owner'::text, 'admin'::text]));

create policy warehouse_user_access_admin_delete
on public.warehouse_user_access
for delete to authenticated
using (private.has_company_access(company_id, array['owner'::text, 'admin'::text]));
