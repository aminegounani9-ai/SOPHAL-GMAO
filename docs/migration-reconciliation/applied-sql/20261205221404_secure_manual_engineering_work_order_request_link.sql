
create or replace function public.link_existing_spare_part_request_to_work_order(
  p_company_id uuid,
  p_panne_id bigint,
  p_request_id uuid
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_panne record;
  v_request record;
  v_equipment record;
  v_link_id uuid;
begin
  if auth.uid() is null then
    raise exception 'Authentification requise' using errcode = '42501';
  end if;

  if not private.has_company_access(p_company_id)
     or not private.has_module_permission(p_company_id, array['requests','spareParts'], 'edit') then
    raise exception 'Accès refusé : droit de modification des demandes requis' using errcode = '42501';
  end if;

  select p.id, p.company_id, p.wo, p.equipment_id
    into v_panne
  from public.pannes p
  where p.id = p_panne_id
    and p.company_id = p_company_id;

  if not found or v_panne.equipment_id is null then
    raise exception 'Ordre de travail introuvable ou sans équipement associé'
      using errcode = '22023';
  end if;

  select r.id, r.company_id, r.equipment_id, r.work_order_reference
    into v_request
  from public.spare_part_requests r
  where r.id = p_request_id
    and r.company_id = p_company_id
  for update;

  if not found then
    raise exception 'Demande magasin introuvable dans cette société'
      using errcode = '22023';
  end if;

  if v_request.equipment_id is distinct from v_panne.equipment_id then
    raise exception 'L’équipement de la demande ne correspond pas à celui du WO'
      using errcode = '22023';
  end if;

  if nullif(btrim(v_request.work_order_reference), '') is not null
     and btrim(v_request.work_order_reference) is distinct from v_panne.wo then
    raise exception 'Cette demande est déjà référencée à un autre WO'
      using errcode = '22023';
  end if;

  select e.site_id, e.unit_id, e.service_id, e.department_id
    into v_equipment
  from public.org_equipment e
  where e.id = v_panne.equipment_id
    and e.company_id = p_company_id;

  if not found then
    raise exception 'Équipement canonique introuvable dans cette société'
      using errcode = '22023';
  end if;

  if not private.can_access_spare_request(p_company_id, p_request_id, 'edit')
     or not private.can_access_spare_part_scope(
       p_company_id,
       v_equipment.site_id,
       v_equipment.unit_id,
       v_equipment.service_id,
       v_equipment.department_id,
       v_panne.equipment_id,
       'edit'
     ) then
    raise exception 'Vous ne disposez pas des droits de modification sur cette demande ou cet équipement'
      using errcode = '42501';
  end if;

  if exists (
    select 1
    from public.engineering_stock_work_order_links l
    where l.company_id = p_company_id
      and l.spare_part_request_id = p_request_id
  ) then
    raise exception 'Cette demande magasin est déjà liée à un ordre de travail'
      using errcode = '23505';
  end if;

  insert into public.engineering_stock_work_order_links (
    company_id, panne_id, spare_part_request_id, created_by
  )
  values (
    p_company_id, p_panne_id, p_request_id, auth.uid()
  )
  returning id into v_link_id;

  return v_link_id;
end;
$function$;

revoke all on function public.link_existing_spare_part_request_to_work_order(uuid, bigint, uuid)
  from public, anon, authenticated;
grant execute on function public.link_existing_spare_part_request_to_work_order(uuid, bigint, uuid)
  to authenticated;

revoke insert on table public.engineering_stock_work_order_links from anon, authenticated;
