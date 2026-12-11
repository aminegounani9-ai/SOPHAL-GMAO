-- Preserve maintenance and parts history and enforce same-company references.

create unique index if not exists ux_pm_programmees_company_id_id
on public.pm_programmees(company_id,id);

-- The old creator column is retained for compatibility, but now references canonical IAM Personnel.
alter table public.pannes
  add constraint pannes_company_creator_personnel_fk
  foreign key(company_id,cree_par_effectif_id)
  references public.iam_personnel(company_id,id)
  on delete restrict;
comment on column public.pannes.cree_par_effectif_id is
  'Legacy column name retained for compatibility; references iam_personnel(company_id,id).';

-- A consumed part line must not disappear when a work order or part reference is removed.
alter table public.panne_pieces drop constraint if exists panne_pieces_panne_id_fkey;
alter table public.panne_pieces drop constraint if exists panne_pieces_piece_id_fkey;
alter table public.panne_pieces
  add constraint panne_pieces_company_panne_fk
  foreign key(company_id,panne_id)
  references public.pannes(company_id,id)
  on delete restrict;
alter table public.panne_pieces
  add constraint panne_pieces_company_part_fk
  foreign key(company_id,piece_id)
  references public.engineering_part_refs(company_id,id)
  on delete restrict;

-- Machine-to-part compatibility references are tenant-safe and retained as history.
alter table public.machine_pieces drop constraint if exists machine_pieces_piece_id_fkey;
alter table public.machine_pieces
  add constraint machine_pieces_company_part_fk
  foreign key(company_id,piece_id)
  references public.engineering_part_refs(company_id,id)
  on delete restrict;

-- A completed PM must survive; deleting its planned PM is restricted.
alter table public.pm_realisees drop constraint if exists pm_realisees_id_pm_prog_fkey;
alter table public.pm_realisees
  add constraint pm_realisees_company_planned_pm_fk
  foreign key(company_id,id_pm_prog)
  references public.pm_programmees(company_id,id)
  on delete restrict;

-- Remove redundant single-column cascading FKs; the composite same-company FKs remain authoritative.
alter table public.engineering_stock_work_order_links
  drop constraint if exists engineering_stock_work_order_links_panne_id_fkey;
alter table public.engineering_stock_work_order_links
  drop constraint if exists engineering_stock_work_order_links_spare_part_request_id_fkey;
