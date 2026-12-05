create or replace function public.create_engineering_linked_spare_part_request(
  p_panne_id bigint,
  p_company_id uuid,
  p_request_number text,
  p_lines jsonb,
  p_requested_for text default null,
  p_department text default null,
  p_priority text default 'normal',
  p_required_date date default null,
  p_justification text default null,
  p_site_id uuid default null,
  p_unit_id uuid default null,
  p_service_id uuid default null,
  p_department_id uuid default null,
  p_equipment_id uuid default null,
  p_requested_for_user_id uuid default null
)
returns uuid
language plpgsql
security invoker
set search_path = ''
as $function$
declare
  v_panne record;
  v_equipment record;
  v_request_id uuid;
begin
  if auth.uid() is null then
    raise exception 'Authentification requise' using errcode = '42501';
  end if;

  select p.id, p.company_id, p.wo, p.equipment_id
    into v_panne
  from public.pannes p
  where p.id = p_panne_id
    and p.company_id = p_company_id;

  if not found then
    raise exception 'Ordre de travail introuvable ou inaccessible' using errcode = '42501';
  end if;

  select e.id, e.equipment_tag, e.site_id, e.unit_id, e.service_id
    into v_equipment
  from public.org_equipment e
  where e.id = v_panne.equipment_id
    and e.company_id = p_company_id
    and e.is_active = true;

  if not found then
    raise exception 'Équipement de l’ordre de travail introuvable ou inactif';
  end if;

  if p_equipment_id is not null and p_equipment_id <> v_equipment.id then
    raise exception 'L’équipement sélectionné ne correspond pas à l’ordre de travail';
  end if;

  v_request_id := public.create_spare_part_issue_request(
    p_company_id => p_company_id,
    p_request_number => p_request_number,
    p_lines => p_lines,
    p_requested_for => p_requested_for,
    p_department => p_department,
    p_work_order_reference => v_panne.wo,
    p_equipment_tag => v_equipment.equipment_tag,
    p_priority => p_priority,
    p_required_date => p_required_date,
    p_justification => p_justification,
    p_site_id => coalesce(p_site_id, v_equipment.site_id),
    p_unit_id => coalesce(p_unit_id, v_equipment.unit_id),
    p_service_id => coalesce(p_service_id, v_equipment.service_id),
    p_department_id => p_department_id,
    p_equipment_id => v_equipment.id,
    p_requested_for_user_id => p_requested_for_user_id
  );

  insert into public.engineering_stock_work_order_links
    (company_id, panne_id, spare_part_request_id, created_by)
  values
    (p_company_id, v_panne.id, v_request_id, auth.uid());

  return v_request_id;
end;
$function$;

revoke all on function public.create_engineering_linked_spare_part_request(
  bigint, uuid, text, jsonb, text, text, text, date, text, uuid, uuid, uuid, uuid, uuid, uuid
) from public, anon;
grant execute on function public.create_engineering_linked_spare_part_request(
  bigint, uuid, text, jsonb, text, text, text, date, text, uuid, uuid, uuid, uuid, uuid, uuid
) to authenticated;
