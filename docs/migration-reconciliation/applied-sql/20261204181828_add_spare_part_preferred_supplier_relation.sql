create index if not exists spare_part_details_preferred_supplier_id_idx
  on public.spare_part_details (preferred_supplier_id);

alter table public.spare_part_details
  add constraint spare_part_details_preferred_supplier_id_fkey
  foreign key (preferred_supplier_id)
  references public.suppliers (id)
  on update cascade
  on delete set null;

notify pgrst, 'reload schema';