-- A role manager must be able to read the role catalogue and its assignments
-- in order to administer custom roles, even when view is not separately granted.

drop policy if exists iam_roles_select on public.iam_roles;
create policy iam_roles_select on public.iam_roles
for select to authenticated
using (
  exists (
    select 1 from public.company_members m
    where m.company_id=iam_roles.company_id
      and m.user_id=(select auth.uid())
      and m.is_active
  )
  and (
    role_kind='system'
    or private.iam_has_permission(company_id,'iam.roles','view',null)
    or private.iam_has_permission(company_id,'iam.roles','manage',null)
    or private.iam_has_permission(company_id,'iam.users','assign',null)
    or exists(
      select 1 from public.iam_user_roles ur
      where ur.company_id=iam_roles.company_id
        and ur.role_id=iam_roles.id
        and ur.user_id=(select auth.uid())
    )
  )
);

drop policy if exists iam_user_roles_select on public.iam_user_roles;
create policy iam_user_roles_select on public.iam_user_roles
for select to authenticated
using (
  user_id=(select auth.uid())
  or private.iam_has_permission(company_id,'iam.users','view',null)
  or private.iam_has_permission(company_id,'iam.users','assign',null)
  or private.iam_has_permission(company_id,'iam.roles','view',null)
  or private.iam_has_permission(company_id,'iam.roles','manage',null)
);
