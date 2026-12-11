create or replace function private.validate_maintenance_technician_link()
returns trigger
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_name text;
  v_status text;
  v_hired_on date;
  v_departed_on date;
  v_historical_pm boolean := false;
begin
  if tg_op = 'UPDATE'
     and new.technician_personnel_id is not distinct from old.technician_personnel_id
     and new.company_id is not distinct from old.company_id then
    return new;
  end if;

  if new.technician_personnel_id is null then
    return new;
  end if;

  select e.employment_status,
         concat_ws(' ', nullif(btrim(e.last_name), ''), nullif(btrim(e.first_name), '')),
         e.hired_on,
         coalesce(e.departed_on, e.contract_end)
    into v_status, v_name, v_hired_on, v_departed_on
  from public.iam_personnel e
  where e.company_id = new.company_id
    and e.id = new.technician_personnel_id;

  if not found then
    raise exception 'Le technicien doit être un dossier Personnel de la même entreprise.'
      using errcode = '23514';
  end if;

  if v_status <> 'active' then
    if tg_table_name = 'pm_realisees'
       and new.date_debut ~ '^\\d{4}-\\d{2}-\\d{2}'
       and v_hired_on is not null
       and v_departed_on is not null then
      v_historical_pm := new.date_debut::timestamp::date between v_hired_on and v_departed_on;
    end if;

    if not v_historical_pm then
      raise exception 'Un dossier Personnel inactif ne peut être lié qu’à une PM historique exécutée pendant sa période d’emploi.'
        using errcode = '23514';
    end if;
  end if;

  if tg_table_name in ('pannes', 'panne_pieces')
     and not private.iam_personnel_has_equipment_scope(new.company_id, new.technician_personnel_id, new.equipment_id) then
    raise exception 'Le technicien doit être affecté au site, service, département, unité ou équipe de cet équipement avant son affectation au WO.'
      using errcode = '23514';
  end if;

  new.technicien := v_name;
  return new;
end;
$function$;

update public.pm_realisees pm
set technician_personnel_id = p.id
from public.iam_personnel p
where pm.technician_personnel_id is null
  and p.company_id = pm.company_id
  and (
    (upper(btrim(pm.technicien)) = 'KMD' and p.employee_number = '3980')
    or (upper(btrim(pm.technicien)) = 'ABDESSEMED' and p.employee_number = '4060')
    or (upper(btrim(pm.technicien)) in ('KHOUDJA NADIR', 'KHODJA NADIR') and p.employee_number = '3923')
    or (upper(btrim(pm.technicien)) = 'ZEMMOUR LOTFI' and p.employee_number = '3835')
  )
  and pm.date_debut ~ '^\\d{4}-\\d{2}-\\d{2}'
  and p.hired_on is not null
  and coalesce(p.departed_on, p.contract_end) is not null
  and pm.date_debut::timestamp::date between p.hired_on and coalesce(p.departed_on, p.contract_end);