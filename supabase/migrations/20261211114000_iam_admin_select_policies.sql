drop policy if exists iam_roles_select on public.iam_roles;
create policy iam_roles_select on public.iam_roles for select to authenticated
using (
 exists(select 1 from public.company_members m where m.company_id=iam_roles.company_id and m.user_id=auth.uid() and m.is_active)
 and (
  role_kind='system'
  or private.iam_has_permission(company_id,'iam.roles','view',null)
  or private.iam_has_permission(company_id,'iam.users','assign',null)
  or exists(select 1 from public.iam_user_roles ur where ur.company_id=iam_roles.company_id and ur.role_id=iam_roles.id and ur.user_id=auth.uid())
 )
);

drop policy if exists iam_role_permissions_select on public.iam_role_permissions;
create policy iam_role_permissions_select on public.iam_role_permissions for select to authenticated
using (
 private.iam_has_permission(company_id,'iam.roles','view',org_node_id)
 or private.iam_has_permission(company_id,'iam.roles','manage',org_node_id)
 or exists(select 1 from public.iam_user_roles ur where ur.company_id=iam_role_permissions.company_id and ur.role_id=iam_role_permissions.role_id and ur.user_id=auth.uid())
);

drop policy if exists iam_user_roles_select on public.iam_user_roles;
create policy iam_user_roles_select on public.iam_user_roles for select to authenticated
using (
 user_id=auth.uid()
 or private.iam_has_permission(company_id,'iam.users','view',null)
 or private.iam_has_permission(company_id,'iam.users','assign',null)
 or private.iam_has_permission(company_id,'iam.roles','view',null)
);

drop policy if exists iam_user_permissions_select on public.iam_user_permissions;
create policy iam_user_permissions_select on public.iam_user_permissions for select to authenticated
using (
 user_id=auth.uid()
 or private.iam_has_permission(company_id,'iam.users','view',org_node_id)
 or private.iam_has_permission(company_id,'iam.users','manage',org_node_id)
);

drop policy if exists iam_activity_history_select on public.iam_activity_history;
create policy iam_activity_history_select on public.iam_activity_history for select to authenticated
using (
 private.iam_has_permission(company_id,'iam.history','view',org_node_id)
 or private.iam_has_permission(company_id,'iam.users','view',org_node_id)
);
