-- SOPHAL GMAO: restore safe inserts for the complete Engineering forms.
-- Additive only: preserves all existing rows and IDs.
create sequence if not exists public.engineering_part_refs_id_seq;
create sequence if not exists public.machine_pieces_id_seq;
create sequence if not exists public.panne_pieces_id_seq;
create sequence if not exists public.sop_id_seq;

alter sequence public.engineering_part_refs_id_seq owned by public.engineering_part_refs.id;
alter sequence public.machine_pieces_id_seq owned by public.machine_pieces.id;
alter sequence public.panne_pieces_id_seq owned by public.panne_pieces.id;
alter sequence public.sop_id_seq owned by public.sop.id;

alter table public.engineering_part_refs alter column id set default nextval('public.engineering_part_refs_id_seq'::regclass);
alter table public.machine_pieces alter column id set default nextval('public.machine_pieces_id_seq'::regclass);
alter table public.panne_pieces alter column id set default nextval('public.panne_pieces_id_seq'::regclass);
alter table public.sop alter column id set default nextval('public.sop_id_seq'::regclass);

select setval('public.engineering_part_refs_id_seq', coalesce((select max(id) from public.engineering_part_refs), 0) + 1, false);
select setval('public.machine_pieces_id_seq', coalesce((select max(id) from public.machine_pieces), 0) + 1, false);
select setval('public.panne_pieces_id_seq', coalesce((select max(id) from public.panne_pieces), 0) + 1, false);
select setval('public.sop_id_seq', coalesce((select max(id) from public.sop), 0) + 1, false);

grant usage, select on sequence public.engineering_part_refs_id_seq to authenticated;
grant usage, select on sequence public.machine_pieces_id_seq to authenticated;
grant usage, select on sequence public.panne_pieces_id_seq to authenticated;
grant usage, select on sequence public.sop_id_seq to authenticated;

-- The original imported tables also lost their SQLite auto-increment defaults.
create sequence if not exists public.pannes_id_seq;
create sequence if not exists public.pm_programmees_id_seq;
create sequence if not exists public.pm_realisees_id_seq;
create sequence if not exists public.operating_time_id_seq;

alter sequence public.pannes_id_seq owned by public.pannes.id;
alter sequence public.pm_programmees_id_seq owned by public.pm_programmees.id;
alter sequence public.pm_realisees_id_seq owned by public.pm_realisees.id;
alter sequence public.operating_time_id_seq owned by public.operating_time.id;

alter table public.pannes alter column id set default nextval('public.pannes_id_seq'::regclass);
alter table public.pm_programmees alter column id set default nextval('public.pm_programmees_id_seq'::regclass);
alter table public.pm_realisees alter column id set default nextval('public.pm_realisees_id_seq'::regclass);
alter table public.operating_time alter column id set default nextval('public.operating_time_id_seq'::regclass);

select setval('public.pannes_id_seq', coalesce((select max(id) from public.pannes), 0) + 1, false);
select setval('public.pm_programmees_id_seq', coalesce((select max(id) from public.pm_programmees), 0) + 1, false);
select setval('public.pm_realisees_id_seq', coalesce((select max(id) from public.pm_realisees), 0) + 1, false);
select setval('public.operating_time_id_seq', coalesce((select max(id) from public.operating_time), 0) + 1, false);

grant usage, select on sequence public.pannes_id_seq to authenticated;
grant usage, select on sequence public.pm_programmees_id_seq to authenticated;
grant usage, select on sequence public.pm_realisees_id_seq to authenticated;
grant usage, select on sequence public.operating_time_id_seq to authenticated;
