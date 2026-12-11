drop policy if exists iam_reporting_select on public.iam_reporting_lines;
create policy iam_reporting_select on public.iam_reporting_lines for select to authenticated
using(
 user_id=auth.uid()
 or manager_user_id=auth.uid()
 or private.iam_has_permission(company_id,'iam.assignments','view',null)
 or private.iam_has_permission(company_id,'iam.assignments','assign',null)
);
