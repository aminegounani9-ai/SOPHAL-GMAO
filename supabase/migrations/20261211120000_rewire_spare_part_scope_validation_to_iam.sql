create or replace function private.validate_spare_part_scope_fields()
returns trigger language plpgsql security definer set search_path=''
as $$
declare
 v_node public.iam_org_nodes%rowtype;
 v_parent public.iam_org_nodes%rowtype;
 v_site uuid;v_unit uuid;v_service uuid;v_department uuid;v_warehouse uuid;
begin
 if new.equipment_id is not null then
  select e.site_id,e.unit_id,e.service_id,e.department_id,e.equipment_tag,e.org_node_id,e.site_node_id
   into v_site,v_unit,v_service,v_department,new.equipment_tag,new.org_node_id,new.site_node_id
  from public.org_equipment e where e.company_id=new.company_id and e.id=new.equipment_id and e.status='active';
  if not found then raise exception 'L’équipement sélectionné n’appartient pas à cette société ou est inactif.'; end if;
  if new.site_id is null then new.site_id:=v_site; elsif v_site is not null and new.site_id<>v_site then raise exception 'L’équipement ne correspond pas au site.'; end if;
  if new.unit_id is null then new.unit_id:=v_unit; elsif v_unit is not null and new.unit_id<>v_unit then raise exception 'L’équipement ne correspond pas à l’unité.'; end if;
  if new.service_id is null then new.service_id:=v_service; elsif v_service is not null and new.service_id<>v_service then raise exception 'L’équipement ne correspond pas au service.'; end if;
  if new.department_id is null then new.department_id:=v_department; elsif v_department is not null and new.department_id<>v_department then raise exception 'L’équipement ne correspond pas au département.'; end if;
 end if;

 if new.site_id is not null and not exists(select 1 from public.iam_org_nodes n where n.company_id=new.company_id and n.id=new.site_id and n.node_type='site' and n.is_active) then raise exception 'Le site sélectionné est invalide.'; end if;
 if new.department_id is not null and not exists(select 1 from public.iam_org_nodes n where n.company_id=new.company_id and n.id=new.department_id and n.node_type='department' and n.is_active) then raise exception 'Le département sélectionné est invalide.'; end if;
 if new.service_id is not null then
  select * into v_node from public.iam_org_nodes n where n.company_id=new.company_id and n.id=new.service_id and n.node_type='service' and n.is_active;
  if not found then raise exception 'Le service sélectionné est invalide.'; end if;
  if new.site_id is null then new.site_id:=v_node.location_node_id; elsif v_node.location_node_id is not null and new.site_id<>v_node.location_node_id then raise exception 'Le service ne correspond pas au site.'; end if;
  if new.department_id is not null and v_node.parent_id<>new.department_id then raise exception 'Le service ne correspond pas au département.'; end if;
  if new.department_id is null then select n.id into new.department_id from public.iam_org_nodes n where n.company_id=new.company_id and n.id=v_node.parent_id and n.node_type='department'; end if;
 end if;
 if new.unit_id is not null then
  select * into v_node from public.iam_org_nodes n where n.company_id=new.company_id and n.id=new.unit_id and n.node_type='unit' and n.is_active;
  if not found then raise exception 'L’unité sélectionnée est invalide.'; end if;
  if new.site_id is null then new.site_id:=v_node.location_node_id; elsif v_node.location_node_id is not null and new.site_id<>v_node.location_node_id then raise exception 'L’unité ne correspond pas au site.'; end if;
  if new.service_id is not null and v_node.parent_id<>new.service_id then raise exception 'L’unité ne correspond pas au service.'; end if;
  if new.service_id is null then select n.id into new.service_id from public.iam_org_nodes n where n.company_id=new.company_id and n.id=v_node.parent_id and n.node_type='service'; end if;
  if new.department_id is null and new.service_id is not null then select n.id into new.department_id from public.iam_org_nodes n where n.company_id=new.company_id and n.id=(select parent_id from public.iam_org_nodes where company_id=new.company_id and id=new.service_id) and n.node_type='department'; end if;
 end if;

 if new.org_node_id is not null then
  select * into v_node from public.iam_org_nodes n where n.company_id=new.company_id and n.id=new.org_node_id and n.is_active;
  if not found then raise exception 'Le périmètre organisationnel est invalide.'; end if;
  if v_node.node_type='team' then
   select * into v_parent from public.iam_org_nodes n where n.company_id=new.company_id and n.id=v_node.parent_id;
   if v_parent.node_type='unit' then new.unit_id:=coalesce(new.unit_id,v_parent.id); new.service_id:=coalesce(new.service_id,(select parent_id from public.iam_org_nodes where id=v_parent.id)); end if;
  elsif v_node.node_type='unit' then new.unit_id:=coalesce(new.unit_id,v_node.id);
  elsif v_node.node_type='service' then new.service_id:=coalesce(new.service_id,v_node.id);
  elsif v_node.node_type='department' then new.department_id:=coalesce(new.department_id,v_node.id);
  elsif v_node.node_type='site' then new.site_id:=coalesce(new.site_id,v_node.id);
  end if;
  if new.site_id is null then new.site_id:=v_node.location_node_id; end if;
  if new.org_node_id is null then new.org_node_id:=coalesce(new.unit_id,new.service_id,new.department_id,new.site_id); end if;
 else
  new.org_node_id:=coalesce(new.unit_id,new.service_id,new.department_id,new.site_id);
 end if;
 if new.site_node_id is null then new.site_node_id:=new.site_id; end if;

 if tg_table_name='spare_part_details' then
  if new.warehouse_id is not null then
   select w.site_node_id,w.site_id,w.unit_id into v_site,v_site,v_unit from public.warehouses w where w.company_id=new.company_id and w.id=new.warehouse_id;
   if not found then raise exception 'Le magasin sélectionné n’appartient pas à cette société.'; end if;
   if new.site_id is not null and v_site is not null and new.site_id<>v_site then raise exception 'Le magasin ne correspond pas au site de la pièce.'; end if;
   if new.unit_id is not null and v_unit is not null and new.unit_id<>v_unit then raise exception 'Le magasin ne correspond pas à l’unité de la pièce.'; end if;
  end if;
  if new.storage_location_id is not null then
   select l.warehouse_id into v_warehouse from public.storage_locations l where l.company_id=new.company_id and l.id=new.storage_location_id;
   if not found then raise exception 'L’emplacement sélectionné n’appartient pas à cette société.'; end if;
   if new.warehouse_id is null then new.warehouse_id:=v_warehouse; elsif new.warehouse_id<>v_warehouse then raise exception 'L’emplacement ne correspond pas au magasin sélectionné.'; end if;
  end if;
 end if;
 return new;
end;
$$;

create or replace function private.create_spare_part_issue_request(
 p_company_id uuid,p_request_number text,p_lines jsonb,p_requested_for text default null,
 p_department text default null,p_work_order_reference text default null,p_equipment_tag text default null,
 p_priority text default 'normal',p_required_date date default null,p_justification text default null,
 p_site_id uuid default null,p_unit_id uuid default null,p_service_id uuid default null,
 p_department_id uuid default null,p_equipment_id uuid default null,p_requested_for_user_id uuid default null
)
returns uuid language plpgsql security definer set search_path=''
as $$
declare v_site_id uuid;v_unit_id uuid;v_service_id uuid;v_department_id uuid;v_equipment_id uuid;v_equipment_tag text;v_node public.iam_org_nodes%rowtype;v_parent public.iam_org_nodes%rowtype;
begin
 if auth.uid() is null or not private.has_company_access(p_company_id) then raise exception 'Accès refusé' using errcode='42501'; end if;
 if p_requested_for_user_id is distinct from auth.uid() then raise exception 'Le demandeur doit être l’utilisateur connecté' using errcode='42501'; end if;
 if p_equipment_id is not null then
  select e.id,e.site_id,e.unit_id,e.service_id,e.department_id,e.equipment_tag into v_equipment_id,v_site_id,v_unit_id,v_service_id,v_department_id,v_equipment_tag
  from public.org_equipment e where e.company_id=p_company_id and e.id=p_equipment_id and e.status='active';
  if not found then raise exception 'Équipement introuvable ou inactif'; end if;
 elsif p_unit_id is not null then
  select * into v_node from public.iam_org_nodes n where n.company_id=p_company_id and n.id=p_unit_id and n.node_type='unit' and n.is_active;
  if not found then raise exception 'Unité introuvable ou inactive'; end if;
  v_unit_id:=v_node.id;v_site_id:=v_node.location_node_id;
  select * into v_parent from public.iam_org_nodes n where n.company_id=p_company_id and n.id=v_node.parent_id;
  if v_parent.node_type='service' then v_service_id:=v_parent.id;select * into v_node from public.iam_org_nodes n where n.company_id=p_company_id and n.id=v_parent.parent_id;if v_node.node_type='department' then v_department_id:=v_node.id;end if;
  elsif v_parent.node_type='department' then v_department_id:=v_parent.id; end if;
 else
  v_site_id:=p_site_id;v_service_id:=p_service_id;v_department_id:=p_department_id;
  if v_site_id is not null and not exists(select 1 from public.iam_org_nodes n where n.company_id=p_company_id and n.id=v_site_id and n.node_type='site' and n.is_active) then raise exception 'Site invalide'; end if;
  if v_department_id is not null and not exists(select 1 from public.iam_org_nodes n where n.company_id=p_company_id and n.id=v_department_id and n.node_type='department' and n.is_active) then raise exception 'Département invalide'; end if;
  if v_service_id is not null then
   select * into v_node from public.iam_org_nodes n where n.company_id=p_company_id and n.id=v_service_id and n.node_type='service' and n.is_active;
   if not found then raise exception 'Service invalide'; end if;
   if v_site_id is null then v_site_id:=v_node.location_node_id; end if;
   if v_department_id is not null and v_node.parent_id<>v_department_id then raise exception 'Service hors département'; end if;
   if v_department_id is null then select n.id into v_department_id from public.iam_org_nodes n where n.company_id=p_company_id and n.id=v_node.parent_id and n.node_type='department'; end if;
  end if;
 end if;
 if p_site_id is not null and v_site_id is not null and p_site_id<>v_site_id then raise exception 'Site incompatible avec le périmètre sélectionné'; end if;
 if p_service_id is not null and v_service_id is not null and p_service_id<>v_service_id then raise exception 'Service incompatible avec le périmètre sélectionné'; end if;
 if p_department_id is not null and v_department_id is not null and p_department_id<>v_department_id then raise exception 'Département incompatible avec le périmètre sélectionné'; end if;
 if p_unit_id is not null and v_unit_id is not null and p_unit_id<>v_unit_id then raise exception 'Unité incompatible avec le périmètre sélectionné'; end if;
 if p_equipment_id is not null and v_equipment_id is not null and p_equipment_id<>v_equipment_id then raise exception 'Équipement incompatible avec le périmètre sélectionné'; end if;
 if not private.can_access_spare_part_scope(p_company_id,v_site_id,v_unit_id,v_service_id,v_department_id,v_equipment_id,'create') then raise exception 'La demande est hors de votre affectation organisationnelle' using errcode='42501'; end if;
 return public.create_spare_part_issue_request_legacy(
  p_company_id=>p_company_id,p_request_number=>p_request_number,p_lines=>p_lines,p_requested_for=>p_requested_for,
  p_department=>p_department,p_work_order_reference=>p_work_order_reference,p_equipment_tag=>coalesce(v_equipment_tag,p_equipment_tag),
  p_priority=>p_priority,p_required_date=>p_required_date,p_justification=>p_justification,p_site_id=>v_site_id,
  p_unit_id=>v_unit_id,p_service_id=>v_service_id,p_department_id=>v_department_id,p_equipment_id=>v_equipment_id,
  p_requested_for_user_id=>p_requested_for_user_id);
end;
$$;

do $$
declare v_def text;v_old text;v_new text;
begin
 v_def:=pg_get_functiondef('public.create_spare_part_issue_request_legacy(uuid,text,jsonb,text,text,text,text,text,date,text,uuid,uuid,uuid,uuid,uuid,uuid)'::regprocedure);
 v_old:=$old$  IF p_site_id IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM public.org_sites
    WHERE id=p_site_id AND company_id=p_company_id AND is_active
  ) THEN RAISE EXCEPTION 'Site invalide'; END IF;$old$;
 v_new:=$new$  IF p_site_id IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM public.iam_org_nodes WHERE id=p_site_id AND company_id=p_company_id AND node_type='site' AND is_active
  ) THEN RAISE EXCEPTION 'Site invalide'; END IF;$new$;
 if position(v_old in v_def)=0 then raise exception 'Site validation block not found'; end if;v_def:=replace(v_def,v_old,v_new);
 v_old:=$old$  IF p_service_id IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM public.org_services
    WHERE id=p_service_id AND company_id=p_company_id AND is_active
      AND (p_site_id IS NULL OR site_id=p_site_id)
  ) THEN RAISE EXCEPTION 'Service hors du site sélectionné'; END IF;$old$;
 v_new:=$new$  IF p_service_id IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM public.iam_org_nodes
    WHERE id=p_service_id AND company_id=p_company_id AND node_type='service' AND is_active
      AND (p_site_id IS NULL OR location_node_id=p_site_id)
      AND (p_department_id IS NULL OR parent_id=p_department_id)
  ) THEN RAISE EXCEPTION 'Service hors du site ou département sélectionné'; END IF;$new$;
 if position(v_old in v_def)=0 then raise exception 'Service validation block not found'; end if;v_def:=replace(v_def,v_old,v_new);
 v_old:=$old$  IF p_department_id IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM public.org_departments
    WHERE id=p_department_id AND company_id=p_company_id AND is_active
      AND (p_site_id IS NULL OR site_id=p_site_id)
      AND (p_service_id IS NULL OR service_id=p_service_id)
  ) THEN RAISE EXCEPTION 'Département hors du service sélectionné'; END IF;$old$;
 v_new:=$new$  IF p_department_id IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM public.iam_org_nodes
    WHERE id=p_department_id AND company_id=p_company_id AND node_type='department' AND is_active
  ) THEN RAISE EXCEPTION 'Département invalide'; END IF;$new$;
 if position(v_old in v_def)=0 then raise exception 'Department validation block not found'; end if;v_def:=replace(v_def,v_old,v_new);
 v_old:=$old$  IF p_unit_id IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM public.org_units
    WHERE id=p_unit_id AND company_id=p_company_id AND is_active
      AND (p_site_id IS NULL OR site_id=p_site_id)
      AND (p_service_id IS NULL OR service_id=p_service_id)
      AND (p_department_id IS NULL OR department_id=p_department_id)
  ) THEN RAISE EXCEPTION 'Unité hors de l’affectation sélectionnée'; END IF;$old$;
 v_new:=$new$  IF p_unit_id IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM public.iam_org_nodes u
    WHERE u.id=p_unit_id AND u.company_id=p_company_id AND u.node_type='unit' AND u.is_active
      AND (p_site_id IS NULL OR u.location_node_id=p_site_id)
      AND (p_service_id IS NULL OR u.parent_id=p_service_id)
      AND (p_department_id IS NULL OR u.parent_id=p_department_id OR EXISTS(SELECT 1 FROM public.iam_org_nodes s WHERE s.id=u.parent_id AND s.parent_id=p_department_id AND s.node_type='service'))
  ) THEN RAISE EXCEPTION 'Unité hors de l’affectation sélectionnée'; END IF;$new$;
 if position(v_old in v_def)=0 then raise exception 'Unit validation block not found'; end if;v_def:=replace(v_def,v_old,v_new);
 v_old:=$old$  IF p_equipment_id IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM public.org_equipment
    WHERE id=p_equipment_id AND company_id=p_company_id AND is_active
      AND (p_site_id IS NULL OR site_id=p_site_id)
      AND (p_service_id IS NULL OR service_id=p_service_id)
      AND (p_department_id IS NULL OR department_id=p_department_id)
      AND (p_unit_id IS NULL OR unit_id=p_unit_id)
  ) THEN RAISE EXCEPTION 'Équipement hors de l’affectation sélectionnée'; END IF;$old$;
 v_new:=$new$  IF p_equipment_id IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM public.org_equipment
    WHERE id=p_equipment_id AND company_id=p_company_id AND status='active'
      AND (p_site_id IS NULL OR site_node_id=p_site_id)
      AND (p_unit_id IS NULL OR unit_id=p_unit_id)
      AND (p_service_id IS NULL OR service_id=p_service_id)
      AND (p_department_id IS NULL OR department_id=p_department_id)
  ) THEN RAISE EXCEPTION 'Équipement hors de l’affectation sélectionnée'; END IF;$new$;
 if position(v_old in v_def)=0 then raise exception 'Equipment validation block not found'; end if;v_def:=replace(v_def,v_old,v_new);
 v_old:=$old$      SELECT 1
      FROM public.spare_part_unit_assignments a
      JOIN public.org_units u ON u.company_id=a.company_id AND u.id=a.unit_id
      WHERE a.company_id=p_company_id AND a.product_id=v_product AND a.unit_id=p_unit_id
        AND private.can_access_spare_part_scope(p_company_id,u.site_id,u.id,u.service_id,NULL,NULL,'view')$old$;
 v_new:=$new$      SELECT 1
      FROM public.spare_part_unit_assignments a
      WHERE a.company_id=p_company_id AND a.product_id=v_product AND a.org_node_id=p_unit_id
        AND private.iam_user_has_org_scope(p_company_id,a.org_node_id)$new$;
 if position(v_old in v_def)=0 then raise exception 'Spare part unit assignment block not found'; end if;v_def:=replace(v_def,v_old,v_new);
 execute v_def;
end $$;

revoke all on function public.create_spare_part_issue_request_legacy(uuid,text,jsonb,text,text,text,text,text,date,text,uuid,uuid,uuid,uuid,uuid,uuid) from public,anon,authenticated;
grant execute on function public.create_spare_part_issue_request_legacy(uuid,text,jsonb,text,text,text,text,text,date,text,uuid,uuid,uuid,uuid,uuid,uuid) to service_role;
