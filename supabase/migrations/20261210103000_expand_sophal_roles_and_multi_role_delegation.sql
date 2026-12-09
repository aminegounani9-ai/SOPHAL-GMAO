alter table public.company_members drop constraint if exists company_members_role_check;
alter table public.company_members add constraint company_members_role_check check (
 role = any(array[
  'owner','admin','director','manager','supervisor','shift_leader',
  'project_responsible','warehouse','sales','viewer','staff','technician',
  'warehouse_manager','storekeeper','helper','civil_work_technician',
  'maintenance_planner','reliability_engineer','stock_controller',
  'procurement_officer','quality_officer','production_supervisor',
  'viewer_auditor','document_controller'
 ]::text[])
);

create or replace function private.can_delegate_user_scope_assignment(
 _company_id uuid,_target_user_id uuid,_scope_type text,_scope_id uuid,
 _can_view boolean,_can_create boolean,_can_edit boolean,_can_delete boolean,
 _can_approve boolean,_can_issue boolean,_can_receive boolean,_can_transfer boolean,
 _can_inventory boolean,_projects_can_view boolean,_projects_can_create boolean,
 _projects_can_edit boolean,_projects_can_delete boolean,_projects_can_approve boolean
)
returns boolean
language sql stable security definer set search_path=''
as $function$
 with member_ranks as (
  select m.user_id,m.reports_to_user_id,m.is_active,
   greatest(
    case m.role when 'owner' then 100 when 'admin' then 100 when 'director' then 90
     when 'manager' then 80 when 'supervisor' then 70 when 'shift_leader' then 60
     when 'production_supervisor' then 55 when 'maintenance_planner' then 45
     when 'reliability_engineer' then 45 when 'technician' then 40
     when 'warehouse_manager' then 40 when 'warehouse' then 40 when 'storekeeper' then 35
     when 'stock_controller' then 35 when 'procurement_officer' then 35
     when 'quality_officer' then 35 when 'project_responsible' then 35
     when 'civil_work_technician' then 30 when 'helper' then 20
     when 'viewer_auditor' then 10 when 'viewer' then 10 when 'staff' then 10 else 0 end,
    coalesce((select max(case a.role_key
     when 'owner' then 100 when 'admin' then 100 when 'director' then 90
     when 'manager' then 80 when 'supervisor' then 70 when 'shift_leader' then 60
     when 'production_supervisor' then 55 when 'maintenance_planner' then 45
     when 'reliability_engineer' then 45 when 'technician' then 40
     when 'warehouse_manager' then 40 when 'warehouse' then 40 when 'storekeeper' then 35
     when 'stock_controller' then 35 when 'procurement_officer' then 35
     when 'quality_officer' then 35 when 'project_responsible' then 35
     when 'civil_work_technician' then 30 when 'helper' then 20
     when 'viewer_auditor' then 10 when 'viewer' then 10 when 'staff' then 10 else 0 end)
     from public.user_role_assignments a where a.company_id=m.company_id and a.user_id=m.user_id),0)
   ) as role_rank
  from public.company_members m
  where m.company_id=_company_id
 ),
 caller as (select * from member_ranks where user_id=(select auth.uid())),
 target as (select * from member_ranks where user_id=_target_user_id),
 own_scope as (
  select a.* from public.user_scope_assignments a
  where a.company_id=_company_id and a.user_id=(select auth.uid())
   and a.scope_type=_scope_type and a.scope_id=_scope_id
 )
 select private.has_company_access(_company_id,array['owner','admin'])
 or exists(
  select 1 from caller c cross join target t cross join own_scope s
  where c.is_active and t.reports_to_user_id=c.user_id
   and c.role_rank>=60 and t.role_rank<c.role_rank
   and (not coalesce(_can_view,false) or s.can_view)
   and (not coalesce(_can_create,false) or s.can_create)
   and (not coalesce(_can_edit,false) or s.can_edit)
   and (not coalesce(_can_delete,false) or s.can_delete)
   and (not coalesce(_can_approve,false) or s.can_approve)
   and (not coalesce(_can_issue,false) or s.can_issue)
   and (not coalesce(_can_receive,false) or s.can_receive)
   and (not coalesce(_can_transfer,false) or s.can_transfer)
   and (not coalesce(_can_inventory,false) or s.can_inventory)
   and (not coalesce(_projects_can_view,false) or coalesce(s.projects_can_view,false))
   and (not coalesce(_projects_can_create,false) or coalesce(s.projects_can_create,false))
   and (not coalesce(_projects_can_edit,false) or coalesce(s.projects_can_edit,false))
   and (not coalesce(_projects_can_delete,false) or coalesce(s.projects_can_delete,false))
   and (not coalesce(_projects_can_approve,false) or coalesce(s.projects_can_approve,false))
 );
$function$;
