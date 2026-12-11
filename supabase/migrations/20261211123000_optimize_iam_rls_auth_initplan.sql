drop policy if exists iam_assignments_select on public.iam_assignments;
create policy iam_assignments_select on public.iam_assignments for select to authenticated
using (
  user_id = (select auth.uid())
  or exists (
    select 1 from public.iam_user_personnel_links l
    where l.company_id=iam_assignments.company_id
      and l.user_id=(select auth.uid())
      and l.personnel_id=iam_assignments.personnel_id
  )
  or private.iam_has_permission(company_id,'iam.assignments','view',org_node_id)
);

drop policy if exists iam_personnel_select on public.iam_personnel;
create policy iam_personnel_select on public.iam_personnel for select to authenticated
using (
  private.iam_has_permission(company_id,'iam.personnel','view',null)
  or exists (
    select 1 from public.iam_user_personnel_links l
    where l.company_id=iam_personnel.company_id
      and l.personnel_id=iam_personnel.id
      and l.user_id=(select auth.uid())
  )
);

drop policy if exists iam_reporting_select on public.iam_reporting_lines;
create policy iam_reporting_select on public.iam_reporting_lines for select to authenticated
using (
  user_id=(select auth.uid())
  or manager_user_id=(select auth.uid())
  or private.iam_has_permission(company_id,'iam.assignments','view',null)
);

drop policy if exists iam_role_permissions_select on public.iam_role_permissions;
create policy iam_role_permissions_select on public.iam_role_permissions for select to authenticated
using (
  private.iam_has_permission(company_id,'iam.roles','view',org_node_id)
  or private.iam_has_permission(company_id,'iam.roles','manage',org_node_id)
  or exists (
    select 1 from public.iam_user_roles ur
    where ur.company_id=iam_role_permissions.company_id
      and ur.role_id=iam_role_permissions.role_id
      and ur.user_id=(select auth.uid())
  )
);

drop policy if exists iam_user_permissions_select on public.iam_user_permissions;
create policy iam_user_permissions_select on public.iam_user_permissions for select to authenticated
using (
  user_id=(select auth.uid())
  or private.iam_has_permission(company_id,'iam.users','view',org_node_id)
  or private.iam_has_permission(company_id,'iam.users','manage',org_node_id)
);

drop policy if exists iam_links_select on public.iam_user_personnel_links;
create policy iam_links_select on public.iam_user_personnel_links for select to authenticated
using (
  user_id=(select auth.uid())
  or private.iam_has_permission(company_id,'iam.users','view',null)
  or private.iam_has_permission(company_id,'iam.personnel','view',null)
);

drop policy if exists iam_profiles_select on public.iam_user_profiles;
create policy iam_profiles_select on public.iam_user_profiles for select to authenticated
using (
  user_id=(select auth.uid())
  or private.iam_has_permission(company_id,'iam.users','view',null)
);

drop policy if exists iam_profiles_update on public.iam_user_profiles;
create policy iam_profiles_update on public.iam_user_profiles for update to authenticated
using (
  user_id=(select auth.uid())
  or private.iam_has_permission(company_id,'iam.users','edit',null)
)
with check (
  user_id=(select auth.uid())
  or private.iam_has_permission(company_id,'iam.users','edit',null)
);

drop policy if exists iam_warehouse_access_select on public.iam_warehouse_access;
create policy iam_warehouse_access_select on public.iam_warehouse_access for select to authenticated
using (
  user_id=(select auth.uid())
  or private.iam_has_permission(company_id,'iam.assignments','view',null)
);
