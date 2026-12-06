ALTER TABLE public.spare_part_repair_cycles
  ADD CONSTRAINT spare_part_repair_cycles_product_id_fkey
  FOREIGN KEY (product_id)
  REFERENCES public.products(id)
  ON UPDATE CASCADE
  ON DELETE RESTRICT;

NOTIFY pgrst, 'reload schema';