create or replace function private.iam_user_can_view_org_node(p_company_id uuid,p_node_id uuid)
returns boolean language sql stable security definer set search_path=''
as $$
 select exists(select 1 from public.company_members m where m.company_id=p_company_id and m.user_id=(select auth.uid()) and m.is_active and m.role='owner')
 or exists(
  with recursive assigned(node_id) as (
   select a.org_node_id from public.iam_assignments a where a.company_id=p_company_id and a.user_id=(select auth.uid()) and a.is_active and (a.valid_until is null or a.valid_until>=current_date)
   union
   select a.org_node_id from public.iam_user_personnel_links l join public.iam_assignments a on a.company_id=l.company_id and a.personnel_id=l.personnel_id
   where l.company_id=p_company_id and l.user_id=(select auth.uid()) and a.is_active and (a.valid_until is null or a.valid_until>=current_date)
  ),
  target_ancestors(id,parent_id) as (
   select n.id,n.parent_id from public.iam_org_nodes n where n.company_id=p_company_id and n.id=p_node_id
   union all select n.id,n.parent_id from public.iam_org_nodes n join target_ancestors a on n.id=a.parent_id where n.company_id=p_company_id
  ),
  assigned_ancestors(id,parent_id) as (
   select n.id,n.parent_id from public.iam_org_nodes n join assigned a on a.node_id=n.id where n.company_id=p_company_id
   union all select n.id,n.parent_id from public.iam_org_nodes n join assigned_ancestors a on n.id=a.parent_id where n.company_id=p_company_id
  )
  select 1 where exists(select 1 from assigned a join target_ancestors t on t.id=a.node_id)
     or exists(select 1 from assigned_ancestors a where a.id=p_node_id)
 )
$$;
revoke all on function private.iam_user_can_view_org_node(uuid,uuid) from public,anon;
grant execute on function private.iam_user_can_view_org_node(uuid,uuid) to authenticated,service_role;

drop policy if exists iam_org_nodes_select on public.iam_org_nodes;
create policy iam_org_nodes_select on public.iam_org_nodes for select to authenticated
using (private.iam_user_can_view_org_node(company_id,id) or private.iam_has_permission(company_id,'iam.organization','view',id));

drop policy if exists iam_assignments_select on public.iam_assignments;
create policy iam_assignments_select on public.iam_assignments for select to authenticated
using (
 user_id=auth.uid()
 or exists(select 1 from public.iam_user_personnel_links l where l.company_id=iam_assignments.company_id and l.user_id=auth.uid() and l.personnel_id=iam_assignments.personnel_id)
 or private.iam_has_permission(company_id,'iam.assignments','view',org_node_id)
);

drop policy if exists iam_personnel_select on public.iam_personnel;
create policy iam_personnel_select on public.iam_personnel for select to authenticated
using (
 private.iam_has_permission(company_id,'iam.personnel','view',null)
 or exists(select 1 from public.iam_user_personnel_links l where l.company_id=iam_personnel.company_id and l.personnel_id=iam_personnel.id and l.user_id=auth.uid())
);

drop policy if exists iam_role_permissions_select on public.iam_role_permissions;
create policy iam_role_permissions_select on public.iam_role_permissions for select to authenticated
using (
 private.iam_has_permission(company_id,'iam.roles','view',org_node_id)
 or exists(select 1 from public.iam_user_roles ur where ur.company_id=iam_role_permissions.company_id and ur.role_id=iam_role_permissions.role_id and ur.user_id=auth.uid())
);

drop policy if exists iam_roles_select on public.iam_roles;
create policy iam_roles_select on public.iam_roles for select to authenticated
using (
 exists(select 1 from public.company_members m where m.company_id=iam_roles.company_id and m.user_id=auth.uid() and m.is_active)
 and (role_kind='system' or private.iam_has_permission(company_id,'iam.roles','view',null)
   or exists(select 1 from public.iam_user_roles ur where ur.company_id=iam_roles.company_id and ur.role_id=iam_roles.id and ur.user_id=auth.uid()))
);

drop policy if exists iam_reporting_select on public.iam_reporting_lines;
create policy iam_reporting_select on public.iam_reporting_lines for select to authenticated
using (user_id=auth.uid() or manager_user_id=auth.uid() or private.iam_has_permission(company_id,'iam.assignments','view',null));
