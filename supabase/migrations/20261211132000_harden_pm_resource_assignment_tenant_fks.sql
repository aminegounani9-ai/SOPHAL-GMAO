create unique index if not exists ux_engineering_pm_resource_assignments_company_id_id
on public.engineering_pm_resource_assignments(company_id,id);

alter table public.engineering_pm_resource_assignments
 drop constraint if exists engineering_pm_resource_assignments_iam_personnel_fk;
alter table public.engineering_pm_resource_assignments
 drop constraint if exists engineering_pm_resource_assignments_pm_id_fkey;

alter table public.engineering_pm_resource_assignments
 add constraint engineering_pm_resource_assignments_company_personnel_fk
 foreign key(company_id,employee_id)
 references public.iam_personnel(company_id,id)
 on delete restrict;
alter table public.engineering_pm_resource_assignments
 add constraint engineering_pm_resource_assignments_company_pm_fk
 foreign key(company_id,pm_id)
 references public.pm_programmees(company_id,id)
 on delete restrict;

alter table public.engineering_pm_resource_assignment_history
 add constraint engineering_pm_resource_assignment_history_company_personnel_fk
 foreign key(company_id,employee_id)
 references public.iam_personnel(company_id,id)
 on delete restrict;
alter table public.engineering_pm_resource_assignment_history
 add constraint engineering_pm_resource_assignment_history_company_pm_fk
 foreign key(company_id,pm_id)
 references public.pm_programmees(company_id,id)
 on delete restrict;

create index if not exists engineering_pm_resource_assignments_company_employee_idx
 on public.engineering_pm_resource_assignments(company_id,employee_id);
create index if not exists engineering_pm_resource_assignments_company_pm_idx
 on public.engineering_pm_resource_assignments(company_id,pm_id);
