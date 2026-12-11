-- Avoid an RLS recursion path through warehouses while checking IAM warehouse-access policies.
drop policy if exists iam_warehouse_access_select on public.iam_warehouse_access;
drop policy if exists iam_warehouse_access_insert on public.iam_warehouse_access;
drop policy if exists iam_warehouse_access_update on public.iam_warehouse_access;
drop policy if exists iam_warehouse_access_delete on public.iam_warehouse_access;

create policy iam_warehouse_access_select on public.iam_warehouse_access for select to authenticated
using (user_id=auth.uid() or private.iam_has_permission(company_id,'iam.assignments','view',null));
create policy iam_warehouse_access_insert on public.iam_warehouse_access for insert to authenticated
with check (private.iam_has_permission(company_id,'iam.assignments','assign',null));
create policy iam_warehouse_access_update on public.iam_warehouse_access for update to authenticated
using (private.iam_has_permission(company_id,'iam.assignments','assign',null))
with check (private.iam_has_permission(company_id,'iam.assignments','assign',null));
create policy iam_warehouse_access_delete on public.iam_warehouse_access for delete to authenticated
using (private.iam_has_permission(company_id,'iam.assignments','assign',null));
