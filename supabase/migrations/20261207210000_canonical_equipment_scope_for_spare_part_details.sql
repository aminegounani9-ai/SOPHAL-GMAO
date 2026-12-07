-- Equipment is the authoritative assignment scope for equipment-linked spare parts.
-- Keep legacy department_id intact for traceability; it no longer overrides equipment scope.
create or replace function private.validate_spare_part_scope_fields()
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
  v_warehouse uuid;
begin
  if new.department_id is not null then
    select d.site_id,d.unit_id,d.service_id
      into v_site,v_unit,v_service
    from public.org_departments d
    where d.company_id=new.company_id and d.id=new.department_id;
    if not found then
      raise exception 'Le département sélectionné n''appartient pas à cette société.';
    end if;
    if new.equipment_id is null then
      if new.site_id is null then new.site_id:=v_site;
      elsif v_site is not null and new.site_id<>v_site then
        raise exception 'Le département ne correspond pas au site.';
      end if;
      if v_unit is not null then
        if new.unit_id is null then new.unit_id:=v_unit;
        elsif new.unit_id<>v_unit then
          raise exception 'Le département ne correspond pas à l''unité.';
        end if;
      end if;
      if v_service is not null then
        if new.service_id is null then new.service_id:=v_service;
        elsif new.service_id<>v_service then
          raise exception 'Le département ne correspond pas au service.';
        end if;
      end if;
    end if;
  end if;

  if new.equipment_id is not null then
    select e.site_id,e.unit_id,e.service_id,e.department_id,e.equipment_tag
      into v_site,v_unit,v_service,v_department,new.equipment_tag
    from public.org_equipment e
    where e.company_id=new.company_id and e.id=new.equipment_id;
    if not found then
      raise exception 'L''équipement sélectionné n''appartient pas à cette société.';
    end if;
    if new.site_id is null then new.site_id:=v_site;
    elsif v_site is not null and new.site_id<>v_site then
      raise exception 'L''équipement ne correspond pas au site.';
    end if;
    if new.unit_id is null then new.unit_id:=v_unit;
    elsif v_unit is not null and new.unit_id<>v_unit then
      raise exception 'L''équipement ne correspond pas à l''unité.';
    end if;
    if new.service_id is null then new.service_id:=v_service;
    elsif v_service is not null and new.service_id<>v_service then
      raise exception 'L''équipement ne correspond pas au service.';
    end if;
    if new.department_id is null then new.department_id:=v_department; end if;
  else
    if new.site_id is not null and not exists(
      select 1 from public.org_sites s where s.company_id=new.company_id and s.id=new.site_id
    ) then
      raise exception 'Le site sélectionné n''appartient pas à cette société.';
    end if;
    if new.unit_id is not null then
      select u.site_id into v_site from public.org_units u
      where u.company_id=new.company_id and u.id=new.unit_id;
      if not found then raise exception 'L''unité sélectionnée n''appartient pas à cette société.'; end if;
      if new.site_id is null then new.site_id:=v_site;
      elsif new.site_id<>v_site then raise exception 'L''unité ne correspond pas au site.'; end if;
    end if;
    if new.service_id is not null then
      select s.site_id,s.unit_id into v_site,v_unit from public.org_services s
      where s.company_id=new.company_id and s.id=new.service_id;
      if not found then raise exception 'Le service sélectionné n''appartient pas à cette société.'; end if;
      if new.site_id is null then new.site_id:=v_site;
      elsif new.site_id<>v_site then raise exception 'Le service ne correspond pas au site.'; end if;
      if v_unit is not null then
        if new.unit_id is null then new.unit_id:=v_unit;
        elsif new.unit_id<>v_unit then raise exception 'Le service ne correspond pas à l''unité.'; end if;
      end if;
    end if;
  end if;

  if new.warehouse_id is not null then
    select w.site_id,w.unit_id into v_site,v_unit from public.warehouses w
    where w.company_id=new.company_id and w.id=new.warehouse_id;
    if not found then raise exception 'Le magasin sélectionné n''appartient pas à cette société.'; end if;
    if new.site_id is not null and v_site is not null and new.site_id<>v_site then
      raise exception 'Le magasin ne correspond pas au site de la pièce.';
    end if;
    if new.unit_id is not null and v_unit is not null and new.unit_id<>v_unit then
      raise exception 'Le magasin ne correspond pas à l''unité de la pièce.';
    end if;
  end if;

  if new.storage_location_id is not null then
    select l.warehouse_id into v_warehouse from public.storage_locations l
    where l.company_id=new.company_id and l.id=new.storage_location_id;
    if not found then raise exception 'L''emplacement sélectionné n''appartient pas à cette société.'; end if;
    if new.warehouse_id is null then new.warehouse_id:=v_warehouse;
    elsif new.warehouse_id<>v_warehouse then
      raise exception 'L''emplacement ne correspond pas au magasin sélectionné.';
    end if;
  end if;
  return new;
end;
$function$;

-- Synchronize only hierarchy fields; preserve department_id and all stock/business data.
update public.spare_part_details d
set site_id=e.site_id,
    unit_id=e.unit_id,
    service_id=e.service_id,
    equipment_tag=e.equipment_tag,
    updated_at=now()
from public.org_equipment e
where d.company_id='496c6d2b-df22-4859-af96-48196b0a39c3'
  and d.company_id=e.company_id
  and d.equipment_id=e.id
  and (
    d.site_id is distinct from e.site_id
    or d.unit_id is distinct from e.unit_id
    or d.service_id is distinct from e.service_id
    or d.equipment_tag is distinct from e.equipment_tag
  );
