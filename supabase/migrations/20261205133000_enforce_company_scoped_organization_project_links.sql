-- Tenant-safe organization and project execution relationships.
-- Preflight read-only joins on the live SOPHAL tenant returned zero orphan references
-- for all non-null organization and project/task links covered below.
-- No operational rows are modified or deleted.

create unique index if not exists ux_org_managements_company_id_id on public.org_managements(company_id,id);
create unique index if not exists ux_projects_company_id_id on public.projects(company_id,id);
create unique index if not exists ux_project_tasks_company_project_id on public.project_tasks(company_id,project_id,id);

do $$
declare r record;
begin
  for r in
    select * from (values
      ('org_equipment','site_id','org_sites','fk_org_equipment_company_site'),
      ('org_equipment','unit_id','org_units','fk_org_equipment_company_unit'),
      ('org_equipment','service_id','org_services','fk_org_equipment_company_service'),
      ('org_equipment','department_id','org_departments','fk_org_equipment_company_department'),
      ('org_units','site_id','org_sites','fk_org_units_company_site'),
      ('org_units','service_id','org_services','fk_org_units_company_service'),
      ('org_units','department_id','org_departments','fk_org_units_company_department'),
      ('org_services','site_id','org_sites','fk_org_services_company_site'),
      ('org_services','management_id','org_managements','fk_org_services_company_management'),
      ('org_departments','site_id','org_sites','fk_org_departments_company_site'),
      ('org_departments','unit_id','org_units','fk_org_departments_company_unit'),
      ('org_departments','service_id','org_services','fk_org_departments_company_service'),
      ('org_sites','management_id','org_managements','fk_org_sites_company_management'),
      ('projects','site_id','org_sites','fk_projects_company_site'),
      ('projects','unit_id','org_units','fk_projects_company_unit'),
      ('projects','service_id','org_services','fk_projects_company_service'),
      ('projects','department_id','org_departments','fk_projects_company_department'),
      ('projects','management_id','org_managements','fk_projects_company_management'),
      ('projects','equipment_id','org_equipment','fk_projects_company_equipment'),
      ('project_tasks','project_id','projects','fk_project_tasks_company_project'),
      ('project_task_assignees','project_id','projects','fk_task_assignees_company_project'),
      ('project_task_comments','project_id','projects','fk_task_comments_company_project'),
      ('project_task_dependencies','project_id','projects','fk_task_dependencies_company_project'),
      ('project_activity','project_id','projects','fk_project_activity_company_project'),
      ('project_issues','project_id','projects','fk_project_issues_company_project'),
      ('project_risks','project_id','projects','fk_project_risks_company_project'),
      ('project_milestones','project_id','projects','fk_project_milestones_company_project'),
      ('project_documents','project_id','projects','fk_project_documents_company_project'),
      ('project_meetings','project_id','projects','fk_project_meetings_company_project'),
      ('project_change_requests','project_id','projects','fk_project_changes_company_project'),
      ('project_team_members','project_id','projects','fk_project_team_company_project'),
      ('project_raci','project_id','projects','fk_project_raci_company_project')
    ) as x(child_table,child_column,parent_table,constraint_name)
  loop
    if not exists (select 1 from pg_constraint where conname=r.constraint_name and conrelid=to_regclass('public.'||r.child_table)) then
      execute format(
        'alter table public.%I add constraint %I foreign key (company_id,%I) references public.%I(company_id,id) on update cascade on delete restrict not valid',
        r.child_table,r.constraint_name,r.child_column,r.parent_table
      );
    end if;
    execute format('alter table public.%I validate constraint %I',r.child_table,r.constraint_name);
  end loop;
end $$;

do $$
declare r record;
begin
  for r in
    select * from (values
      ('project_tasks','parent_task_id','fk_project_tasks_company_parent'),
      ('project_task_assignees','task_id','fk_task_assignees_company_task'),
      ('project_task_comments','task_id','fk_task_comments_company_task'),
      ('project_task_dependencies','task_id','fk_task_dependencies_company_task'),
      ('project_task_dependencies','depends_on_task_id','fk_task_dependencies_company_prerequisite'),
      ('project_activity','task_id','fk_project_activity_company_task'),
      ('project_raci','task_id','fk_project_raci_company_task')
    ) as x(child_table,child_column,constraint_name)
  loop
    if not exists (select 1 from pg_constraint where conname=r.constraint_name and conrelid=to_regclass('public.'||r.child_table)) then
      execute format(
        'alter table public.%I add constraint %I foreign key (company_id,project_id,%I) references public.project_tasks(company_id,project_id,id) on update cascade on delete restrict not valid',
        r.child_table,r.constraint_name,r.child_column
      );
    end if;
    execute format('alter table public.%I validate constraint %I',r.child_table,r.constraint_name);
  end loop;
end $$;
