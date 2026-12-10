-- Add write-time hierarchy validation for organizational units.
-- Existing records are intentionally not rewritten by this migration.
create or replace function private.validate_org_hierarchy()
returns trigger
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_site uuid;
  v_unit uuid;
  v_service uuid;
  v_department uuid;
begin
  if tg_table_name='org_units' then
    if new.service_id is not null then
      select site_id into v_site from public.org_services
      where id=new.service_id and company_id=new.company_id;
      if v_site is distinct from new.site_id then
        raise exception 'Le service de l’unité doit appartenir au même site.';
      end if;
    end if;
    if new.department_id is not null then
      select site_id,service_id,unit_id into v_site,v_service,v_unit
      from public.org_departments
      where id=new.department_id and company_id=new.company_id;
      if v_site is distinct from new.site_id
        or (v_service is not null and v_service is distinct from new.service_id)
        or (v_unit is not null and v_unit is distinct from new.id) then
        raise exception 'Le département de l’unité doit correspondre au même site, service et unité.';
      end if;
    end if;
  elsif tg_table_name='org_services' then
    if new.unit_id is not null then
      select site_id into v_site from public.org_units where id=new.unit_id and company_id=new.company_id;
      if v_site is distinct from new.site_id then raise exception 'Le service et son unité doivent appartenir au même site.'; end if;
    end if;
  elsif tg_table_name='org_departments' then
    if new.unit_id is not null then
      select site_id into v_site from public.org_units where id=new.unit_id and company_id=new.company_id;
      if v_site is distinct from new.site_id then raise exception 'Le département et son unité doivent appartenir au même site.'; end if;
    end if;
    if new.service_id is not null then
      select site_id,unit_id into v_site,v_unit from public.org_services where id=new.service_id and company_id=new.company_id;
      if v_site is distinct from new.site_id or (new.unit_id is not null and v_unit is not null and v_unit is distinct from new.unit_id) then
        raise exception 'Le service du département doit appartenir au même site et à la même unité.';
      end if;
    end if;
  elsif tg_table_name='org_equipment' then
    if new.unit_id is not null then
      select site_id into v_site from public.org_units where id=new.unit_id and company_id=new.company_id;
      if v_site is distinct from new.site_id then raise exception 'L''équipement et son unité doivent appartenir au même site.'; end if;
    end if;
    if new.service_id is not null then
      select site_id,unit_id into v_site,v_unit from public.org_services where id=new.service_id and company_id=new.company_id;
      if v_site is distinct from new.site_id or (new.unit_id is not null and v_unit is not null and v_unit is distinct from new.unit_id) then
        raise exception 'Le service de l''équipement doit correspondre au même site et à la même unité.';
      end if;
    end if;
    if new.department_id is not null then
      select site_id,unit_id,service_id into v_site,v_unit,v_service from public.org_departments where id=new.department_id and company_id=new.company_id;
      if v_site is distinct from new.site_id or (new.unit_id is not null and v_unit is not null and v_unit is distinct from new.unit_id) or (new.service_id is not null and v_service is not null and v_service is distinct from new.service_id) then
        raise exception 'Le département de l''équipement ne correspond pas à son site, unité ou service.';
      end if;
    end if;
  elsif tg_table_name='warehouses' then
    if new.unit_id is not null then
      select site_id into v_site from public.org_units where id=new.unit_id and company_id=new.company_id;
      if new.site_id is null or v_site is distinct from new.site_id then raise exception 'Un entrepôt lié à une unité doit utiliser le même site.'; end if;
    end if;
    if new.service_id is not null then
      select site_id,unit_id into v_site,v_unit from public.org_services where id=new.service_id and company_id=new.company_id;
      if new.site_id is null or v_site is distinct from new.site_id or (new.unit_id is not null and v_unit is not null and v_unit is distinct from new.unit_id) then
        raise exception 'Le service de l''entrepôt doit correspondre au site et à l''unité.';
      end if;
    end if;
    if new.department_id is not null then
      select site_id,unit_id,service_id into v_site,v_unit,v_service from public.org_departments where id=new.department_id and company_id=new.company_id;
      if new.site_id is null or v_site is distinct from new.site_id or (new.unit_id is not null and v_unit is not null and v_unit is distinct from new.unit_id) or (new.service_id is not null and v_service is not null and v_service is distinct from new.service_id) then
        raise exception 'Le département de l''entrepôt doit correspondre à son site, unité et service.';
      end if;
    end if;
    if new.equipment_id is not null then
      select site_id,unit_id,service_id,department_id into v_site,v_unit,v_service,v_department from public.org_equipment where id=new.equipment_id and company_id=new.company_id;
      if new.site_id is null or v_site is distinct from new.site_id or (new.unit_id is not null and v_unit is not null and v_unit is distinct from new.unit_id) or (new.service_id is not null and v_service is not null and v_service is distinct from new.service_id) or (new.department_id is not null and v_department is not null and v_department is distinct from new.department_id) then
        raise exception 'L''équipement de l''entrepôt ne correspond pas à son site, unité, service ou département.';
      end if;
    end if;
  end if;
  return new;
end;
$function$;

drop trigger if exists validate_org_units_hierarchy on public.org_units;
create trigger validate_org_units_hierarchy
before insert or update of site_id,service_id,department_id
on public.org_units
for each row execute function private.validate_org_hierarchy();
