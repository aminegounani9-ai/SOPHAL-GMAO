-- Multi-role directory for SOPHAL GMAO.
-- Existing company_members.role remains the compatibility/primary security role.
-- Additional role labels never grant data access by themselves: module permissions
-- and user_scope_assignments remain the effective access controls.
create table if not exists public.user_role_catalog (
  role_key text primary key,
  label_fr text not null,
  label_en text not null,
  label_ar text not null,
  role_group text not null default 'operations',
  sort_order integer not null default 100,
  is_system boolean not null default true,
  created_at timestamptz not null default now()
);

insert into public.user_role_catalog(role_key,label_fr,label_en,label_ar,role_group,sort_order)
values
 ('owner','Propriétaire','Owner','مالك','administration',1),
 ('admin','Administrateur','Admin','مدير النظام','administration',2),
 ('director','Directeur','Director','مدير','management',3),
 ('manager','Manager','Manager','مسير','management',4),
 ('supervisor','Superviseur','Supervisor','مشرف','management',5),
 ('shift_leader','Chef d’équipe','Shift Leader','رئيس فريق','management',6),
 ('technician','Technicien','Technician','تقني','maintenance',10),
 ('warehouse_manager','Responsable magasin','Warehouse Manager','مسؤول المخزن','warehouse',11),
 ('storekeeper','Magasinier','Storekeeper','أمين مخزن','warehouse',12),
 ('helper','Aide / Helper','Helper','مساعد','operations',13),
 ('civil_work_technician','Technicien travaux civils','Civil Work Technician','تقني أشغال مدنية','engineering',14),
 ('maintenance_planner','Planificateur maintenance','Maintenance Planner','مخطط الصيانة','maintenance',15),
 ('reliability_engineer','Ingénieur fiabilité','Reliability Engineer','مهندس الاعتمادية','maintenance',16),
 ('stock_controller','Contrôleur de stock','Stock Controller','مراقب المخزون','warehouse',17),
 ('procurement_officer','Chargé des achats','Procurement Officer','مسؤول المشتريات','procurement',18),
 ('quality_officer','Responsable qualité','Quality Officer','مسؤول الجودة','quality',19),
 ('production_supervisor','Superviseur production','Production Supervisor','مشرف الإنتاج','production',20),
 ('viewer_auditor','Auditeur / Consultation','Viewer / Auditor','مدقق / قراءة فقط','quality',21),
 ('document_controller','Gestionnaire documentaire','Document Controller','مسؤول الوثائق','quality',22),
 ('project_responsible','Responsable projet','Project Responsible','مسؤول مشروع','projects',23),
 ('warehouse','Magasinier (ancien rôle)','Warehouse (legacy)','مخزن (قديم)','legacy',90),
 ('viewer','Consultation (ancien rôle)','Viewer (legacy)','مشاهدة (قديم)','legacy',91),
 ('staff','Employé (ancien rôle)','Staff (legacy)','موظف (قديم)','legacy',92),
 ('sales','Commercial','Sales','مبيعات','legacy',93)
on conflict(role_key) do update set
 label_fr=excluded.label_fr,label_en=excluded.label_en,label_ar=excluded.label_ar,
 role_group=excluded.role_group,sort_order=excluded.sort_order;

create table if not exists public.user_role_assignments (
 id uuid primary key default gen_random_uuid(),
 company_id uuid not null references public.companies(id) on update cascade on delete restrict,
 user_id uuid not null,
 role_key text not null references public.user_role_catalog(role_key) on update cascade on delete restrict,
 is_primary boolean not null default false,
 assigned_by uuid,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint user_role_assignments_member_fk
   foreign key(company_id,user_id) references public.company_members(company_id,user_id) on update cascade on delete cascade,
 constraint user_role_assignments_unique unique(company_id,user_id,role_key)
);

create index if not exists idx_user_role_assignments_company_user
 on public.user_role_assignments(company_id,user_id);
create index if not exists idx_user_role_assignments_role
 on public.user_role_assignments(company_id,role_key,user_id);

-- Backfill the existing primary role without changing any existing account or access.
insert into public.user_role_assignments(company_id,user_id,role_key,is_primary,assigned_by)
select m.company_id,m.user_id,m.role,true,m.created_by
from public.company_members m
join public.user_role_catalog c on c.role_key=m.role
on conflict(company_id,user_id,role_key) do update set is_primary=true;

create or replace function private.can_manage_user_role_assignment(
 _company_id uuid,_target_user_id uuid,_role_key text
)
returns boolean
language sql
stable
security definer
set search_path=''
as $function$
 with caller as (
  select m.role,m.is_active,m.user_id,
   greatest(
    case m.role
     when 'owner' then 100 when 'admin' then 100 when 'director' then 90
     when 'manager' then 80 when 'supervisor' then 70 when 'shift_leader' then 60
     when 'technician' then 40 when 'warehouse' then 40 when 'warehouse_manager' then 40
     when 'storekeeper' then 35 when 'maintenance_planner' then 45
     when 'reliability_engineer' then 45 when 'stock_controller' then 35
     when 'procurement_officer' then 35 when 'quality_officer' then 35
     when 'production_supervisor' then 55 when 'project_responsible' then 35
     when 'civil_work_technician' then 30 when 'helper' then 20
     when 'viewer' then 10 when 'viewer_auditor' then 10 when 'staff' then 10
     else 0 end,
    coalesce((select max(case a.role_key
     when 'owner' then 100 when 'admin' then 100 when 'director' then 90
     when 'manager' then 80 when 'supervisor' then 70 when 'shift_leader' then 60
     when 'technician' then 40 when 'warehouse' then 40 when 'warehouse_manager' then 40
     when 'storekeeper' then 35 when 'maintenance_planner' then 45
     when 'reliability_engineer' then 45 when 'stock_controller' then 35
     when 'procurement_officer' then 35 when 'quality_officer' then 35
     when 'production_supervisor' then 55 when 'project_responsible' then 35
     when 'civil_work_technician' then 30 when 'helper' then 20
     when 'viewer' then 10 when 'viewer_auditor' then 10 when 'staff' then 10
     else 0 end)
     from public.user_role_assignments a
     where a.company_id=m.company_id and a.user_id=m.user_id),0)
   ) as rank
  from public.company_members m
  where m.company_id=_company_id and m.user_id=(select auth.uid()) and m.is_active
 ),
 target as (
  select m.user_id,m.role,m.is_active,m.reports_to_user_id
  from public.company_members m
  where m.company_id=_company_id and m.user_id=_target_user_id
 ),
 target_rank as (
  select greatest(
   case t.role when 'owner' then 100 when 'admin' then 100 when 'director' then 90
    when 'manager' then 80 when 'supervisor' then 70 when 'shift_leader' then 60
    when 'technician' then 40 when 'warehouse' then 40 when 'warehouse_manager' then 40
    when 'storekeeper' then 35 when 'maintenance_planner' then 45 when 'reliability_engineer' then 45
    when 'stock_controller' then 35 when 'procurement_officer' then 35 when 'quality_officer' then 35
    when 'production_supervisor' then 55 when 'project_responsible' then 35
    when 'civil_work_technician' then 30 when 'helper' then 20
    when 'viewer' then 10 when 'viewer_auditor' then 10 when 'staff' then 10 else 0 end,
   coalesce((select max(case a.role_key
    when 'owner' then 100 when 'admin' then 100 when 'director' then 90
    when 'manager' then 80 when 'supervisor' then 70 when 'shift_leader' then 60
    when 'technician' then 40 when 'warehouse' then 40 when 'warehouse_manager' then 40
    when 'storekeeper' then 35 when 'maintenance_planner' then 45 when 'reliability_engineer' then 45
    when 'stock_controller' then 35 when 'procurement_officer' then 35 when 'quality_officer' then 35
    when 'production_supervisor' then 55 when 'project_responsible' then 35
    when 'civil_work_technician' then 30 when 'helper' then 20
    when 'viewer' then 10 when 'viewer_auditor' then 10 when 'staff' then 10 else 0 end)
    from public.user_role_assignments a
    where a.company_id=_company_id and a.user_id=t.user_id),0)
  ) as rank from target t
 )
 select
  private.has_company_access(_company_id,array['owner','admin'])
  or exists(
   select 1 from caller c cross join target t cross join target_rank tr
   where c.is_active and c.user_id<>_target_user_id
    and t.reports_to_user_id=c.user_id
    and c.rank > case _role_key
     when 'owner' then 100 when 'admin' then 100 when 'director' then 90
     when 'manager' then 80 when 'supervisor' then 70 when 'shift_leader' then 60
     when 'technician' then 40 when 'warehouse' then 40 when 'warehouse_manager' then 40
     when 'storekeeper' then 35 when 'maintenance_planner' then 45
     when 'reliability_engineer' then 45 when 'stock_controller' then 35
     when 'procurement_officer' then 35 when 'quality_officer' then 35
     when 'production_supervisor' then 55 when 'project_responsible' then 35
     when 'civil_work_technician' then 30 when 'helper' then 20
     when 'viewer' then 10 when 'viewer_auditor' then 10 when 'staff' then 10
     else 0 end
    and tr.rank <= c.rank
    and _role_key<>'owner'
  );
$function$;

create or replace function private.can_view_user_role_assignments(_company_id uuid,_target_user_id uuid)
returns boolean
language sql stable security definer set search_path=''
as $function$
 select (select auth.uid())=_target_user_id
  or private.has_company_access(_company_id,array['owner','admin'])
  or exists(select 1 from public.company_members manager
    join public.company_members target on target.company_id=manager.company_id
      and target.reports_to_user_id=manager.user_id
    where manager.company_id=_company_id and manager.user_id=(select auth.uid())
      and manager.is_active and target.user_id=_target_user_id);
$function$;

revoke all on function private.can_manage_user_role_assignment(uuid,uuid,text) from public;
revoke all on function private.can_view_user_role_assignments(uuid,uuid) from public;
grant execute on function private.can_manage_user_role_assignment(uuid,uuid,text) to authenticated;
grant execute on function private.can_view_user_role_assignments(uuid,uuid) to authenticated;

alter table public.user_role_catalog enable row level security;
alter table public.user_role_assignments enable row level security;
drop policy if exists user_role_catalog_read on public.user_role_catalog;
create policy user_role_catalog_read on public.user_role_catalog
 for select to authenticated using (true);
drop policy if exists user_role_assignments_read on public.user_role_assignments;
create policy user_role_assignments_read on public.user_role_assignments
 for select to authenticated
 using (private.can_view_user_role_assignments(company_id,user_id));
drop policy if exists user_role_assignments_insert on public.user_role_assignments;
create policy user_role_assignments_insert on public.user_role_assignments
 for insert to authenticated
 with check (private.can_manage_user_role_assignment(company_id,user_id,role_key));
drop policy if exists user_role_assignments_update on public.user_role_assignments;
create policy user_role_assignments_update on public.user_role_assignments
 for update to authenticated
 using (private.can_manage_user_role_assignment(company_id,user_id,role_key))
 with check (private.can_manage_user_role_assignment(company_id,user_id,role_key));
drop policy if exists user_role_assignments_delete on public.user_role_assignments;
create policy user_role_assignments_delete on public.user_role_assignments
 for delete to authenticated
 using (not is_primary and private.can_manage_user_role_assignment(company_id,user_id,role_key));

grant select on public.user_role_catalog to authenticated;
grant select,insert,update,delete on public.user_role_assignments to authenticated;
