-- Applied to SOPHAL-GMAO Supabase project hjuidamnavreywfguhww on 2026-12-05.
-- Preserves all existing operational records. No historical PM or stock rows are deleted.

create table if not exists private.employee_login_rate_limits (
  key_hash text primary key,
  window_started_at timestamptz not null,
  attempt_count integer not null default 0,
  updated_at timestamptz not null default pg_catalog.now(),
  constraint employee_login_rate_limits_count_nonnegative check (attempt_count >= 0)
);
revoke all on table private.employee_login_rate_limits from public, anon, authenticated;
grant select, insert, update, delete on table private.employee_login_rate_limits to service_role;

create or replace function public.consume_employee_login_attempt(p_key_hash text)
returns boolean language plpgsql security definer set search_path to ''
as $function$
declare v_now timestamptz := pg_catalog.clock_timestamp(); v_count integer;
begin
  if p_key_hash is null or p_key_hash !~ '^[0-9a-f]{64}$' then
    raise exception 'Invalid rate-limit key' using errcode = '22023';
  end if;
  insert into private.employee_login_rate_limits(key_hash,window_started_at,attempt_count,updated_at)
  values(p_key_hash,v_now,1,v_now)
  on conflict(key_hash) do update
    set window_started_at=case when private.employee_login_rate_limits.window_started_at <= v_now-interval '15 minutes' then v_now else private.employee_login_rate_limits.window_started_at end,
        attempt_count=case when private.employee_login_rate_limits.window_started_at <= v_now-interval '15 minutes' then 1 else private.employee_login_rate_limits.attempt_count+1 end,
        updated_at=v_now
  returning attempt_count into v_count;
  if pg_catalog.random() < 0.01 then
    delete from private.employee_login_rate_limits where updated_at < v_now-interval '2 days';
  end if;
  return v_count <= 10;
end;
$function$;
revoke all on function public.consume_employee_login_attempt(text) from public,anon,authenticated;
grant execute on function public.consume_employee_login_attempt(text) to service_role;

create or replace function public.complete_engineering_pm(
  p_pm_id bigint,p_technicien text,p_date_debut text,p_date_fin text,
  p_downtime integer default 0,p_commentaire text default null
)
returns bigint language plpgsql security definer set search_path to ''
as $function$
declare
  v_pm public.pm_programmees%rowtype;
  v_equipment public.org_equipment%rowtype;
  v_id bigint;
  v_role text;
begin
  if auth.uid() is null then raise exception 'Authentification requise' using errcode='42501'; end if;
  select * into v_pm from public.pm_programmees where id=p_pm_id for update;
  if not found then raise exception 'PM introuvable'; end if;
  if not private.has_company_role(v_pm.company_id,array['owner','admin','director','manager','supervisor','shift_leader','technician']) then
    raise exception 'Accès refusé' using errcode='42501';
  end if;
  select cm.role into v_role from public.company_members cm
  where cm.company_id=v_pm.company_id and cm.user_id=auth.uid() and cm.is_active;
  if v_role is null then raise exception 'Adhésion active requise' using errcode='42501'; end if;

  if v_role in ('shift_leader','technician') then
    if v_pm.equipment_id is null then raise exception 'Équipement non défini : accès PM refusé' using errcode='42501'; end if;
    select * into v_equipment from public.org_equipment e
    where e.id=v_pm.equipment_id and e.company_id=v_pm.company_id and e.is_active;
    if not found or not (
      private.has_user_permission(v_pm.company_id,'equipment',v_pm.equipment_id,'edit')
      or (v_equipment.unit_id is not null and private.has_user_permission(v_pm.company_id,'unit',v_equipment.unit_id,'edit'))
      or (v_equipment.service_id is not null and private.has_user_permission(v_pm.company_id,'service',v_equipment.service_id,'edit'))
      or (v_equipment.department_id is not null and private.has_user_permission(v_pm.company_id,'department',v_equipment.department_id,'edit'))
      or (v_equipment.site_id is not null and private.has_user_permission(v_pm.company_id,'site',v_equipment.site_id,'edit'))
    ) then raise exception 'PM hors de votre affectation : droit de modification requis' using errcode='42501'; end if;
  end if;

  if v_pm.statut='Réalisée' or exists(select 1 from public.pm_realisees r where r.company_id=v_pm.company_id and r.id_pm_prog=v_pm.id) then
    raise exception 'Cette maintenance préventive a déjà été réalisée' using errcode='23505';
  end if;
  if nullif(btrim(coalesce(p_date_debut,'')),'') is null or nullif(btrim(coalesce(p_date_fin,'')),'') is null then
    raise exception 'Les dates de début et de fin sont obligatoires' using errcode='22007';
  end if;
  if p_date_fin::timestamp < p_date_debut::timestamp then
    raise exception 'La date de fin doit être postérieure à la date de début' using errcode='22007';
  end if;

  insert into public.pm_realisees(
    company_id,uuid,id_pm_prog,equipment_id,machine_tag,machine_designation,unite,
    date_prevue,date_debut,date_fin,downtime,technicien,ponctualite,commentaire,statut,date_creation,source
  ) values (
    v_pm.company_id,gen_random_uuid()::text,v_pm.id,v_pm.equipment_id,v_pm.machine_tag,v_pm.machine_designation,v_pm.unite,
    v_pm.date_prevue,p_date_debut,p_date_fin,greatest(coalesce(p_downtime,0),0),p_technicien,
    case when p_date_fin::date <= (v_pm.date_prevue::date+v_pm.tolerance_jours) then 'À l''heure' else 'En retard' end,
    p_commentaire,'Réalisée',pg_catalog.to_char(pg_catalog.now(),'YYYY-MM-DD HH24:MI:SS'),'sophal-gmao'
  ) returning id into v_id;
  update public.pm_programmees set statut='Réalisée',date_modification=pg_catalog.to_char(pg_catalog.now(),'YYYY-MM-DD HH24:MI:SS')
  where id=p_pm_id and company_id=v_pm.company_id;
  return v_id;
end;
$function$;

create or replace function public.create_engineering_spare_part_request(
  p_company_id uuid,p_panne_id bigint,p_request_number text,p_lines jsonb,p_requested_for text,
  p_department text,p_work_order_reference text,p_equipment_tag text,p_priority text,p_required_date date,
  p_justification text,p_site_id uuid,p_unit_id uuid,p_service_id uuid,p_department_id uuid,
  p_equipment_id uuid,p_requested_for_user_id uuid
)
returns uuid language plpgsql security definer set search_path to ''
as $function$
declare v_panne public.pannes%rowtype; v_request_id uuid;
begin
  if auth.uid() is null then raise exception 'Authentification requise' using errcode='42501'; end if;
  select * into v_panne from public.pannes p where p.id=p_panne_id and p.company_id=p_company_id;
  if not found then raise exception 'Ordre de travail introuvable ou hors société' using errcode='42501'; end if;
  if v_panne.wo is distinct from p_work_order_reference
     or (v_panne.equipment_id is not null and v_panne.equipment_id is distinct from p_equipment_id) then
    raise exception 'La demande ne correspond pas à cet ordre de travail' using errcode='22023';
  end if;
  v_request_id:=public.create_spare_part_issue_request(
    p_company_id,p_request_number,p_lines,p_requested_for,p_department,p_work_order_reference,
    p_equipment_tag,p_priority,p_required_date,p_justification,p_site_id,p_unit_id,p_service_id,
    p_department_id,p_equipment_id,p_requested_for_user_id
  );
  insert into public.engineering_stock_work_order_links(company_id,panne_id,spare_part_request_id,created_by)
  values(p_company_id,p_panne_id,v_request_id,auth.uid());
  return v_request_id;
end;
$function$;
revoke all on function public.create_engineering_spare_part_request(uuid,bigint,text,jsonb,text,text,text,text,text,date,text,uuid,uuid,uuid,uuid,uuid,uuid) from public,anon;
grant execute on function public.create_engineering_spare_part_request(uuid,bigint,text,jsonb,text,text,text,text,text,date,text,uuid,uuid,uuid,uuid,uuid,uuid) to authenticated,service_role;
