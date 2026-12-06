
alter table public.pannes add column if not exists equipment_id uuid;
alter table public.pm_programmees add column if not exists equipment_id uuid;
alter table public.pm_realisees add column if not exists equipment_id uuid;
alter table public.operating_time add column if not exists equipment_id uuid;
alter table public.machine_pieces add column if not exists equipment_id uuid;
alter table public.panne_pieces add column if not exists equipment_id uuid;

update public.pannes p set equipment_id=e.id from public.org_equipment e
where p.equipment_id is null and e.company_id=p.company_id and e.equipment_tag=p.machine;
update public.pm_programmees p set equipment_id=e.id from public.org_equipment e
where p.equipment_id is null and e.company_id=p.company_id and e.equipment_tag=p.machine_tag;
update public.pm_realisees p set equipment_id=e.id from public.org_equipment e
where p.equipment_id is null and e.company_id=p.company_id and e.equipment_tag=p.machine_tag;
update public.operating_time p set equipment_id=e.id from public.org_equipment e
where p.equipment_id is null and e.company_id=p.company_id and e.equipment_tag=p.machine;
update public.machine_pieces p set equipment_id=e.id from public.org_equipment e
where p.equipment_id is null and e.company_id=p.company_id and e.equipment_tag=p.machine;
update public.panne_pieces p set equipment_id=e.id from public.org_equipment e
where p.equipment_id is null and e.company_id=p.company_id and e.equipment_tag=p.machine;

create index if not exists pannes_company_equipment_idx on public.pannes(company_id,equipment_id);
create index if not exists pm_programmees_company_equipment_idx on public.pm_programmees(company_id,equipment_id);
create index if not exists pm_realisees_company_equipment_idx on public.pm_realisees(company_id,equipment_id);
create index if not exists operating_time_company_equipment_idx on public.operating_time(company_id,equipment_id);
create index if not exists machine_pieces_company_equipment_idx on public.machine_pieces(company_id,equipment_id);
create index if not exists panne_pieces_company_equipment_idx on public.panne_pieces(company_id,equipment_id);

do $$
begin
  if not exists(select 1 from pg_constraint where conname='pannes_company_equipment_fkey') then
    alter table public.pannes add constraint pannes_company_equipment_fkey foreign key(company_id,equipment_id) references public.org_equipment(company_id,id) on update cascade on delete restrict;
  end if;
  if not exists(select 1 from pg_constraint where conname='pm_programmees_company_equipment_fkey') then
    alter table public.pm_programmees add constraint pm_programmees_company_equipment_fkey foreign key(company_id,equipment_id) references public.org_equipment(company_id,id) on update cascade on delete restrict;
  end if;
  if not exists(select 1 from pg_constraint where conname='pm_realisees_company_equipment_fkey') then
    alter table public.pm_realisees add constraint pm_realisees_company_equipment_fkey foreign key(company_id,equipment_id) references public.org_equipment(company_id,id) on update cascade on delete restrict;
  end if;
  if not exists(select 1 from pg_constraint where conname='operating_time_company_equipment_fkey') then
    alter table public.operating_time add constraint operating_time_company_equipment_fkey foreign key(company_id,equipment_id) references public.org_equipment(company_id,id) on update cascade on delete restrict;
  end if;
  if not exists(select 1 from pg_constraint where conname='machine_pieces_company_equipment_fkey') then
    alter table public.machine_pieces add constraint machine_pieces_company_equipment_fkey foreign key(company_id,equipment_id) references public.org_equipment(company_id,id) on update cascade on delete restrict;
  end if;
  if not exists(select 1 from pg_constraint where conname='panne_pieces_company_equipment_fkey') then
    alter table public.panne_pieces add constraint panne_pieces_company_equipment_fkey foreign key(company_id,equipment_id) references public.org_equipment(company_id,id) on update cascade on delete restrict;
  end if;
end $$;
notify pgrst, 'reload schema';

create or replace function public.complete_engineering_pm(
  p_pm_id bigint,
  p_technicien text,
  p_date_debut text,
  p_date_fin text,
  p_downtime integer default 0,
  p_commentaire text default null
)
returns bigint
language plpgsql
security definer
set search_path to 'pg_catalog', 'public', 'auth'
as $function$
declare
  v_pm public.pm_programmees%rowtype;
  v_id bigint;
begin
  select * into v_pm from public.pm_programmees where id=p_pm_id for update;
  if not found then raise exception 'PM introuvable'; end if;
  if not private.has_company_role(v_pm.company_id,array['owner','admin','director','manager','supervisor','shift_leader','technician']) then
    raise exception 'Accès refusé';
  end if;
  insert into public.pm_realisees(
    company_id,uuid,id_pm_prog,equipment_id,machine_tag,machine_designation,unite,
    date_prevue,date_debut,date_fin,downtime,technicien,ponctualite,commentaire,statut,date_creation,source
  ) values (
    v_pm.company_id,gen_random_uuid()::text,v_pm.id,v_pm.equipment_id,v_pm.machine_tag,v_pm.machine_designation,v_pm.unite,
    v_pm.date_prevue,p_date_debut,p_date_fin,greatest(coalesce(p_downtime,0),0),p_technicien,
    case when p_date_fin::date <= (v_pm.date_prevue::date + v_pm.tolerance_jours) then 'À l''heure' else 'En retard' end,
    p_commentaire,'Réalisée',to_char(now(),'YYYY-MM-DD HH24:MI:SS'),'sophal-gmao'
  ) returning id into v_id;
  update public.pm_programmees set statut='Réalisée',date_modification=to_char(now(),'YYYY-MM-DD HH24:MI:SS') where id=p_pm_id;
  return v_id;
end
$function$;
