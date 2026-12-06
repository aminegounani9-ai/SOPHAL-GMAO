create index if not exists spare_part_details_product_id_idx
  on public.spare_part_details (product_id);

alter table public.spare_part_details
  add constraint spare_part_details_product_id_fkey
  foreign key (product_id)
  references public.products (id)
  on update cascade
  on delete restrict;

notify pgrst, 'reload schema';