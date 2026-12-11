create or replace function private.create_spare_part_issue_request(
 p_company_id uuid,p_request_number text,p_lines jsonb,p_requested_for text default null,
 p_department text default null,p_work_order_reference text default null,p_equipment_tag text default null,
 p_priority text default 'normal',p_required_date date default null,p_justification text default null,
 p_site_id uuid default null,p_unit_id uuid default null,p_service_id uuid default null,
 p_department_id uuid default null,p_equipment_id uuid default null,p_requested_for_user_id uuid default null
)
returns uuid language plpgsql security definer set search_path=''
as $$
declare
 v_site_id uuid;v_unit_id uuid;v_service_id uuid;v_department_id uuid;v_equipment_id uuid;v_equipment_tag text;
begin
 if auth.uid() is null or not private.has_company_access(p_company_id) then raise exception 'Accès refusé' using errcode='42501'; end if;
 if p_requested_for_user_id is distinct from auth.uid() then raise exception 'Le demandeur doit être l’utilisateur connecté' using errcode='42501'; end if;

 if p_equipment_id is not null then
  select e.id,e.site_id,e.unit_id,coalesce(e.service_id,u.service_id),e.department_id,e.equipment_tag
  into v_equipment_id,v_site_id,v_unit_id,v_service_id,v_department_id,v_equipment_tag
  from public.org_equipment e left join public.org_units u on u.company_id=e.company_id and u.id=e.unit_id
  where e.company_id=p_company_id and e.id=p_equipment_id and e.status='active';
  if not found then raise exception 'Équipement introuvable ou inactif'; end if;
  if p_site_id is not null and p_site_id is distinct from v_site_id then raise exception 'Site incompatible avec l’équipement'; end if;
  if p_unit_id is not null and p_unit_id is distinct from v_unit_id then raise exception 'Unité incompatible avec l’équipement'; end if;
  if p_service_id is not null and p_service_id is distinct from v_service_id then raise exception 'Service incompatible avec l’équipement'; end if;
  if p_department_id is not null and p_department_id is distinct from v_department_id then raise exception 'Département incompatible avec l’équipement'; end if;
 elsif p_unit_id is not null then
  select u.id,u.site_id,u.service_id,u.department_id
  into v_unit_id,v_site_id,v_service_id,v_department_id
  from public.org_units u
  where u.company_id=p_company_id and u.id=p_unit_id and u.is_active;
  if not found then raise exception 'Unité introuvable ou inactive'; end if;
  if p_site_id is not null and p_site_id is distinct from v_site_id then raise exception 'Site incompatible avec l’unité'; end if;
  if p_service_id is not null and p_service_id is distinct from v_service_id then raise exception 'Service incompatible avec l’unité'; end if;
  if p_department_id is not null and p_department_id is distinct from v_department_id then raise exception 'Département incompatible avec l’unité'; end if;
 else
  v_site_id:=p_site_id;v_service_id:=p_service_id;v_department_id:=p_department_id;
  if v_site_id is not null and not exists(select 1 from public.iam_org_nodes n where n.company_id=p_company_id and n.id=v_site_id and n.node_type='site' and n.is_active) then raise exception 'Site invalide'; end if;
  if v_department_id is not null and not exists(select 1 from public.iam_org_nodes n where n.company_id=p_company_id and n.id=v_department_id and n.node_type='department' and n.is_active) then raise exception 'Département invalide'; end if;
  if v_service_id is not null and not exists(select 1 from public.iam_org_nodes n where n.company_id=p_company_id and n.id=v_service_id and n.node_type='service' and n.is_active and (v_department_id is null or n.parent_id=v_department_id)) then raise exception 'Service invalide ou hors département'; end if;
  if v_site_id is null and v_department_id is null and v_service_id is null and not exists(select 1 from public.company_members m where m.company_id=p_company_id and m.user_id=auth.uid() and m.is_active and m.role='owner') then
   raise exception 'Sélectionnez un département, service, unité ou site autorisé' using errcode='42501';
  end if;
 end if;

 if not private.can_access_spare_part_scope(p_company_id,v_site_id,v_unit_id,v_service_id,v_department_id,v_equipment_id,'create') then
  raise exception 'La demande est hors de votre affectation organisationnelle' using errcode='42501';
 end if;

 return public.create_spare_part_issue_request_legacy(
  p_company_id=>p_company_id,p_request_number=>p_request_number,p_lines=>p_lines,
  p_requested_for=>p_requested_for,p_department=>p_department,p_work_order_reference=>p_work_order_reference,
  p_equipment_tag=>coalesce(v_equipment_tag,p_equipment_tag),p_priority=>p_priority,p_required_date=>p_required_date,
  p_justification=>p_justification,p_site_id=>v_site_id,p_unit_id=>v_unit_id,p_service_id=>v_service_id,
  p_department_id=>v_department_id,p_equipment_id=>v_equipment_id,p_requested_for_user_id=>p_requested_for_user_id
 );
end;
$$;

-- Department and service assignments are valid organizational scopes; only an entirely unscoped request is restricted.
do $$
declare v_def text;
begin
 v_def:=pg_get_functiondef('public.create_spare_part_issue_request_legacy(uuid,text,jsonb,text,text,text,text,text,date,text,uuid,uuid,uuid,uuid,uuid,uuid)'::regprocedure);
 v_def:=replace(v_def,
  'IF NOT private.has_company_access(p_company_id,ARRAY[''owner'',''admin'']) AND p_unit_id IS NULL THEN',
  'IF NOT private.has_company_access(p_company_id,ARRAY[''owner'',''admin'']) AND p_unit_id IS NULL AND p_service_id IS NULL AND p_department_id IS NULL AND p_site_id IS NULL THEN');
 execute v_def;
end $$;
