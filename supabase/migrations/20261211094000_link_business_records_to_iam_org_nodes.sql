-- Add canonical organization references to business records while retaining legacy FK columns during transition.
alter table public.org_equipment add column if not exists org_node_id uuid;
alter table public.org_equipment add column if not exists site_node_id uuid;
update public.org_equipment set org_node_id=coalesce(unit_id,service_id,department_id,site_id),site_node_id=site_id
where org_node_id is null or site_node_id is null;
alter table public.org_equipment add constraint org_equipment_iam_node_fk foreign key(company_id,org_node_id) references public.iam_org_nodes(company_id,id) on delete restrict;
alter table public.org_equipment add constraint org_equipment_iam_site_fk foreign key(company_id,site_node_id) references public.iam_org_nodes(company_id,id) on delete restrict;

alter table public.projects add column if not exists org_node_id uuid;
alter table public.projects add column if not exists site_node_id uuid;
update public.projects set org_node_id=coalesce(unit_id,service_id,department_id,management_id,site_id),site_node_id=site_id
where org_node_id is null or site_node_id is null;
alter table public.projects add constraint projects_iam_node_fk foreign key(company_id,org_node_id) references public.iam_org_nodes(company_id,id) on delete restrict;
alter table public.projects add constraint projects_iam_site_fk foreign key(company_id,site_node_id) references public.iam_org_nodes(company_id,id) on delete restrict;

alter table public.spare_part_details add column if not exists org_node_id uuid;
alter table public.spare_part_details add column if not exists site_node_id uuid;
update public.spare_part_details set org_node_id=coalesce(unit_id,service_id,department_id,site_id),site_node_id=site_id
where org_node_id is null or site_node_id is null;
alter table public.spare_part_details add constraint spare_part_details_iam_node_fk foreign key(company_id,org_node_id) references public.iam_org_nodes(company_id,id) on delete restrict;
alter table public.spare_part_details add constraint spare_part_details_iam_site_fk foreign key(company_id,site_node_id) references public.iam_org_nodes(company_id,id) on delete restrict;

alter table public.spare_part_requests add column if not exists org_node_id uuid;
alter table public.spare_part_requests add column if not exists site_node_id uuid;
update public.spare_part_requests set org_node_id=coalesce(unit_id,service_id,department_id,site_id),site_node_id=site_id
where org_node_id is null or site_node_id is null;
alter table public.spare_part_requests add constraint spare_part_requests_iam_node_fk foreign key(company_id,org_node_id) references public.iam_org_nodes(company_id,id) on delete restrict;
alter table public.spare_part_requests add constraint spare_part_requests_iam_site_fk foreign key(company_id,site_node_id) references public.iam_org_nodes(company_id,id) on delete restrict;

alter table public.warehouses add column if not exists org_node_id uuid;
alter table public.warehouses add column if not exists site_node_id uuid;
update public.warehouses set org_node_id=coalesce(unit_id,service_id,department_id,site_id),site_node_id=site_id
where org_node_id is null or site_node_id is null;
alter table public.warehouses add constraint warehouses_iam_node_fk foreign key(company_id,org_node_id) references public.iam_org_nodes(company_id,id) on delete restrict;
alter table public.warehouses add constraint warehouses_iam_site_fk foreign key(company_id,site_node_id) references public.iam_org_nodes(company_id,id) on delete restrict;

alter table public.spare_part_equipment_compatibility add column if not exists org_node_id uuid;
update public.spare_part_equipment_compatibility set org_node_id=unit_id where org_node_id is null;
alter table public.spare_part_equipment_compatibility add constraint spare_compat_iam_node_fk foreign key(company_id,org_node_id) references public.iam_org_nodes(company_id,id) on delete restrict;

alter table public.spare_part_unit_assignments add column if not exists org_node_id uuid;
update public.spare_part_unit_assignments set org_node_id=unit_id where org_node_id is null;
alter table public.spare_part_unit_assignments add constraint spare_unit_assign_iam_node_fk foreign key(company_id,org_node_id) references public.iam_org_nodes(company_id,id) on delete restrict;

alter table public.warehouse_unit_assignments add column if not exists org_node_id uuid;
update public.warehouse_unit_assignments set org_node_id=unit_id where org_node_id is null;
alter table public.warehouse_unit_assignments add constraint wh_unit_assign_iam_node_fk foreign key(company_id,org_node_id) references public.iam_org_nodes(company_id,id) on delete restrict;

alter table public.warehouse_service_assignments add column if not exists org_node_id uuid;
update public.warehouse_service_assignments set org_node_id=service_id where org_node_id is null;
alter table public.warehouse_service_assignments add constraint wh_service_assign_iam_node_fk foreign key(company_id,org_node_id) references public.iam_org_nodes(company_id,id) on delete restrict;

create index if not exists org_equipment_iam_node_idx on public.org_equipment(company_id,org_node_id);
create index if not exists projects_iam_node_idx on public.projects(company_id,org_node_id);
create index if not exists spare_part_details_iam_node_idx on public.spare_part_details(company_id,org_node_id);
create index if not exists spare_part_requests_iam_node_idx on public.spare_part_requests(company_id,org_node_id);
create index if not exists warehouses_iam_node_idx on public.warehouses(company_id,org_node_id);
create index if not exists spare_compat_iam_node_idx on public.spare_part_equipment_compatibility(company_id,org_node_id);
create index if not exists spare_unit_assign_iam_node_idx on public.spare_part_unit_assignments(company_id,org_node_id);
create index if not exists wh_unit_assign_iam_node_idx on public.warehouse_unit_assignments(company_id,org_node_id);
create index if not exists wh_service_assign_iam_node_idx on public.warehouse_service_assignments(company_id,org_node_id);
