create index if not exists spare_part_details_site_id_idx on public.spare_part_details(site_id);
create index if not exists spare_part_details_unit_id_idx on public.spare_part_details(unit_id);
create index if not exists spare_part_details_service_id_idx on public.spare_part_details(service_id);
create index if not exists spare_part_details_department_id_idx on public.spare_part_details(department_id);
create index if not exists spare_part_details_equipment_id_idx on public.spare_part_details(equipment_id);
create index if not exists spare_part_details_warehouse_id_idx on public.spare_part_details(warehouse_id);
create index if not exists spare_part_details_storage_location_id_idx on public.spare_part_details(storage_location_id);

alter table public.spare_part_details
  add constraint spare_part_details_site_id_fkey foreign key (site_id) references public.org_sites(id) on update cascade on delete set null,
  add constraint spare_part_details_unit_id_fkey foreign key (unit_id) references public.org_units(id) on update cascade on delete set null,
  add constraint spare_part_details_service_id_fkey foreign key (service_id) references public.org_services(id) on update cascade on delete set null,
  add constraint spare_part_details_department_id_fkey foreign key (department_id) references public.org_departments(id) on update cascade on delete set null,
  add constraint spare_part_details_equipment_id_fkey foreign key (equipment_id) references public.org_equipment(id) on update cascade on delete set null,
  add constraint spare_part_details_warehouse_id_fkey foreign key (warehouse_id) references public.warehouses(id) on update cascade on delete set null,
  add constraint spare_part_details_storage_location_id_fkey foreign key (storage_location_id) references public.storage_locations(id) on update cascade on delete set null;

notify pgrst, 'reload schema';