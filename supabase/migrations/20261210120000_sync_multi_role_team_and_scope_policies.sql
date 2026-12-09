-- Synchronize direct-report visibility and delegated scope maintenance with multi-role assignments.
drop policy if exists user_scope_assignments_delegate_delete on public.user_scope_assignments;
create policy user_scope_assignments_delegate_delete
on public.user_scope_assignments for delete to authenticated
using (private.can_delegate_user_scope_assignment(
 company_id,user_id,scope_type,scope_id,can_view,can_create,can_edit,can_delete,
 can_approve,can_issue,can_receive,can_transfer,can_inventory,
 projects_can_view,projects_can_create,projects_can_edit,projects_can_delete,projects_can_approve
));

drop policy if exists user_scope_assignments_direct_responsible_read on public.user_scope_assignments;
create policy user_scope_assignments_direct_responsible_read
on public.user_scope_assignments for select to authenticated
using (private.can_delegate_user_scope_assignment(
 company_id,user_id,scope_type,scope_id,can_view,can_create,can_edit,can_delete,
 can_approve,can_issue,can_receive,can_transfer,can_inventory,
 projects_can_view,projects_can_create,projects_can_edit,projects_can_delete,projects_can_approve
));

create or replace function public.list_company_users_with_names(p_company_id uuid)
returns table(
 user_id uuid,email text,full_name text,role text,is_active boolean,
 created_at timestamptz,can_manage boolean
)
language plpgsql
security definer
set search_path=''
as $function$
declare
 caller_role text;
 caller_roles text[];
 caller_rank integer;
 caller_is_admin boolean;
begin
 if auth.uid() is null then
  raise exception 'Not authorized' using errcode='42501';
 end if;

 select cm.role into caller_role
 from public.company_members cm
 where cm.company_id=p_company_id and cm.user_id=auth.uid() and cm.is_active;
 if caller_role is null then
  raise exception 'Not authorized' using errcode='42501';
 end if;

 select coalesce(array_agg(distinct role_key),'{}'::text[])
 into caller_roles
 from (
  select caller_role as role_key
  union all
  select ura.role_key from public.user_role_assignments ura
  where ura.company_id=p_company_id and ura.user_id=auth.uid()
 ) r;

 caller_is_admin := caller_role in ('owner','admin');
 select coalesce(max(case role_key
  when 'owner' then 100 when 'admin' then 100 when 'director' then 90
  when 'manager' then 80 when 'supervisor' then 70 when 'shift_leader' then 60
  when 'production_supervisor' then 55 when 'maintenance_planner' then 45
  when 'reliability_engineer' then 45 when 'technician' then 40
  when 'warehouse_manager' then 40 when 'warehouse' then 40 when 'storekeeper' then 35
  when 'stock_controller' then 35 when 'procurement_officer' then 35
  when 'quality_officer' then 35 when 'project_responsible' then 35
  when 'civil_work_technician' then 30 when 'helper' then 20
  when 'viewer_auditor' then 10 when 'viewer' then 10 when 'staff' then 10
  when 'sales' then 10 when 'document_controller' then 10 else 0 end),0)
 into caller_rank from unnest(caller_roles) as roles(role_key);

 if not caller_is_admin and caller_rank<60 and not (
  'project_responsible'=any(caller_roles) and exists(
   select 1 from public.projects p where p.company_id=p_company_id
    and (p.project_manager_id=auth.uid() or p.responsible_user_id=auth.uid())
  )
 ) then
  raise exception 'Not authorized' using errcode='42501';
 end if;

 return query
 select cm.user_id,au.email::text,
  coalesce(nullif(trim(au.raw_user_meta_data->>'full_name'),''),
           nullif(trim(au.raw_user_meta_data->>'name'),''),'Utilisateur')::text,
  cm.role,cm.is_active,cm.created_at,
  case
   when caller_is_admin then cm.user_id<>auth.uid()
   when cm.reports_to_user_id=auth.uid() and (
    select greatest(
     case cm.role when 'owner' then 100 when 'admin' then 100 when 'director' then 90
      when 'manager' then 80 when 'supervisor' then 70 when 'shift_leader' then 60
      when 'production_supervisor' then 55 when 'maintenance_planner' then 45
      when 'reliability_engineer' then 45 when 'technician' then 40
      when 'warehouse_manager' then 40 when 'warehouse' then 40 when 'storekeeper' then 35
      when 'stock_controller' then 35 when 'procurement_officer' then 35
      when 'quality_officer' then 35 when 'project_responsible' then 35
      when 'civil_work_technician' then 30 when 'helper' then 20
      when 'viewer_auditor' then 10 when 'viewer' then 10 when 'staff' then 10
      when 'sales' then 10 when 'document_controller' then 10 else 0 end,
     coalesce((select max(case ura.role_key
      when 'owner' then 100 when 'admin' then 100 when 'director' then 90
      when 'manager' then 80 when 'supervisor' then 70 when 'shift_leader' then 60
      when 'production_supervisor' then 55 when 'maintenance_planner' then 45
      when 'reliability_engineer' then 45 when 'technician' then 40
      when 'warehouse_manager' then 40 when 'warehouse' then 40 when 'storekeeper' then 35
      when 'stock_controller' then 35 when 'procurement_officer' then 35
      when 'quality_officer' then 35 when 'project_responsible' then 35
      when 'civil_work_technician' then 30 when 'helper' then 20
      when 'viewer_auditor' then 10 when 'viewer' then 10 when 'staff' then 10
      when 'sales' then 10 when 'document_controller' then 10 else 0 end)
      from public.user_role_assignments ura where ura.company_id=cm.company_id and ura.user_id=cm.user_id),0)
    ) < caller_rank
   ) then true
   else false
  end as can_manage
 from public.company_members cm
 join auth.users au on au.id=cm.user_id
 where cm.company_id=p_company_id and cm.user_id<>auth.uid()
  and (
   caller_is_admin
   or (cm.reports_to_user_id=auth.uid() and (
    select greatest(
     case cm.role when 'owner' then 100 when 'admin' then 100 when 'director' then 90
      when 'manager' then 80 when 'supervisor' then 70 when 'shift_leader' then 60
      when 'production_supervisor' then 55 when 'maintenance_planner' then 45
      when 'reliability_engineer' then 45 when 'technician' then 40
      when 'warehouse_manager' then 40 when 'warehouse' then 40 when 'storekeeper' then 35
      when 'stock_controller' then 35 when 'procurement_officer' then 35
      when 'quality_officer' then 35 when 'project_responsible' then 35
      when 'civil_work_technician' then 30 when 'helper' then 20
      when 'viewer_auditor' then 10 when 'viewer' then 10 when 'staff' then 10
      when 'sales' then 10 when 'document_controller' then 10 else 0 end,
     coalesce((select max(case ura.role_key
      when 'owner' then 100 when 'admin' then 100 when 'director' then 90
      when 'manager' then 80 when 'supervisor' then 70 when 'shift_leader' then 60
      when 'production_supervisor' then 55 when 'maintenance_planner' then 45
      when 'reliability_engineer' then 45 when 'technician' then 40
      when 'warehouse_manager' then 40 when 'warehouse' then 40 when 'storekeeper' then 35
      when 'stock_controller' then 35 when 'procurement_officer' then 35
      when 'quality_officer' then 35 when 'project_responsible' then 35
      when 'civil_work_technician' then 30 when 'helper' then 20
      when 'viewer_auditor' then 10 when 'viewer' then 10 when 'staff' then 10
      when 'sales' then 10 when 'document_controller' then 10 else 0 end)
      from public.user_role_assignments ura where ura.company_id=cm.company_id and ura.user_id=cm.user_id),0)
    ) < caller_rank
   ))
   or ('project_responsible'=any(caller_roles) and exists(
    select 1 from public.project_team_members ptm
    join public.projects p on p.company_id=ptm.company_id and p.id=ptm.project_id
    where ptm.company_id=p_company_id and ptm.user_id=cm.user_id
     and (p.project_manager_id=auth.uid() or p.responsible_user_id=auth.uid())
   ))
  )
 order by cm.created_at desc;
end;
$function$;
