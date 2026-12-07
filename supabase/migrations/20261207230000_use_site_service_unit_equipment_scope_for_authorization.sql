-- Active access hierarchy: Site -> Service -> Unit -> Equipment.
-- Legacy department columns and records remain in place for audit/history, but no longer grant access.
create or replace function private.has_scope_assignment(
  _company_id uuid,_permission text,_management_id uuid,_site_id uuid,_service_id uuid,
  _department_id uuid,_unit_id uuid,_equipment_id uuid,_warehouse_id uuid
) returns boolean
language sql stable security definer set search_path to ''
as $function$
  select private.has_company_access(_company_id)
    and (
      private.has_company_access(_company_id,array['owner','admin'])
      or exists (
        select 1 from public.user_scope_assignments a
        where a.company_id=_company_id and a.user_id=(select auth.uid())
          and case _permission
            when 'view' then a.can_view when 'create' then a.can_create
            when 'edit' then a.can_edit when 'delete' then a.can_delete
            when 'approve' then a.can_approve when 'issue' then a.can_issue
            when 'receive' then a.can_receive when 'transfer' then a.can_transfer
            when 'inventory' then a.can_inventory else false end
          and (
            (a.scope_type='management' and a.scope_id=_management_id)
            or (a.scope_type='site' and a.scope_id=_site_id)
            or (a.scope_type='service' and a.scope_id=_service_id)
            or (a.scope_type='unit' and a.scope_id=_unit_id)
            or (a.scope_type='equipment' and a.scope_id=_equipment_id)
            or (a.scope_type='warehouse' and a.scope_id=_warehouse_id)
          )
      )
    );
$function$;

create or replace function private.can_view_org_equipment(_company_id uuid,_equipment_id uuid)
returns boolean language sql stable security definer set search_path to ''
as $function$
  select exists (
    select 1
    from public.org_equipment e
    left join public.org_units u on u.company_id=e.company_id and u.id=e.unit_id
    left join public.org_services sv on sv.company_id=e.company_id and sv.id=coalesce(e.service_id,u.service_id)
    left join public.org_sites st on st.company_id=e.company_id and st.id=coalesce(e.site_id,u.site_id,sv.site_id)
    where e.company_id=_company_id and e.id=_equipment_id
      and private.has_scope_assignment(
        _company_id,'view',coalesce(st.management_id,sv.management_id),
        coalesce(e.site_id,u.site_id,sv.site_id),
        coalesce(e.service_id,u.service_id),null,e.unit_id,e.id,null
      )
  );
$function$;

create or replace function private.can_access_equipment_tag(_company_id uuid,_equipment_tag text,_permission text default 'view')
returns boolean language sql stable security definer set search_path to ''
as $function$
  select private.has_company_access(_company_id,array['owner','admin'])
    or (
      nullif(btrim(_equipment_tag),'') is null
      and private.has_any_scope_permission(_company_id,_permission)
    )
    or exists(
      select 1
      from public.org_equipment e
      left join public.org_units u on u.company_id=e.company_id and u.id=e.unit_id
      left join public.org_services sv on sv.company_id=e.company_id and sv.id=coalesce(e.service_id,u.service_id)
      left join public.org_sites st on st.company_id=e.company_id and st.id=coalesce(e.site_id,u.site_id,sv.site_id)
      where e.company_id=_company_id and e.equipment_tag=_equipment_tag
        and (
          private.has_scope_assignment(
            _company_id,_permission,coalesce(st.management_id,sv.management_id),
            coalesce(e.site_id,u.site_id,sv.site_id),
            coalesce(e.service_id,u.service_id),null,e.unit_id,e.id,null
          )
          or exists(
            select 1 from public.warehouses w
            where w.company_id=e.company_id and w.equipment_id=e.id
              and private.has_scope_assignment(
                _company_id,_permission,coalesce(st.management_id,sv.management_id),
                coalesce(w.site_id,e.site_id,u.site_id,sv.site_id),
                coalesce(w.service_id,e.service_id,u.service_id),null,
                coalesce(w.unit_id,e.unit_id),e.id,w.id
              )
          )
        )
    );
$function$;

create or replace function private.can_access_spare_part_scope(
  _company_id uuid,_site_id uuid,_unit_id uuid,_service_id uuid,
  _department_id uuid,_equipment_id uuid,_permission text default 'view'
) returns boolean language sql stable security definer set search_path to ''
as $function$
  select private.has_scope_assignment(
    _company_id,_permission,coalesce(st.management_id,sv.management_id),
    coalesce(e.site_id,u.site_id,sv.site_id,_site_id),
    coalesce(e.service_id,u.service_id,_service_id),
    null,coalesce(e.unit_id,u.id,_unit_id),_equipment_id,null
  )
  from (select 1) seed
  left join public.org_equipment e
    on e.company_id=_company_id and e.id=_equipment_id
  left join public.org_units u
    on u.company_id=_company_id and u.id=coalesce(_unit_id,e.unit_id)
  left join public.org_services sv
    on sv.company_id=_company_id and sv.id=coalesce(e.service_id,u.service_id,_service_id)
  left join public.org_sites st
    on st.company_id=_company_id and st.id=coalesce(e.site_id,u.site_id,sv.site_id,_site_id);
$function$;

create or replace function private.can_view_org_unit(_company_id uuid,_unit_id uuid)
returns boolean language sql stable security definer set search_path to ''
as $function$
  select private.has_company_access(_company_id,array['owner','admin'])
    or exists (
      select 1 from public.org_units u
      left join public.org_services sv on sv.company_id=u.company_id and sv.id=u.service_id
      left join public.org_sites st on st.company_id=u.company_id and st.id=u.site_id
      where u.company_id=_company_id and u.id=_unit_id
        and private.has_scope_assignment(
          _company_id,'view',coalesce(st.management_id,sv.management_id),u.site_id,
          coalesce(u.service_id,sv.id),null,u.id,null,null
        )
    )
    or exists (
      select 1 from public.org_equipment e
      where e.company_id=_company_id and e.unit_id=_unit_id
        and private.can_view_org_equipment(_company_id,e.id)
    )
    or exists (
      select 1 from public.warehouses w
      where w.company_id=_company_id and w.unit_id=_unit_id
        and private.can_access_warehouse(_company_id,w.id,'view')
    );
$function$;

create or replace function public.create_engineering_linked_spare_part_request(
  p_panne_id bigint,p_company_id uuid,p_request_number text,p_lines jsonb,
  p_requested_for text default null,p_department text default null,
  p_priority text default 'normal',p_required_date date default null,
  p_justification text default null,p_site_id uuid default null,p_unit_id uuid default null,
  p_service_id uuid default null,p_department_id uuid default null,
  p_equipment_id uuid default null,p_requested_for_user_id uuid default null
) returns uuid language plpgsql security definer set search_path to ''
as $function$
declare
  v_panne record;
  v_equipment record;
  v_request_id uuid;
  v_site_id uuid;
  v_unit_id uuid;
  v_service_id uuid;
begin
  if auth.uid() is null
     or not private.has_company_access(p_company_id)
     or not private.has_module_permission(p_company_id,array['requests','spareParts','engRequests'],'create') then
    raise exception 'Accès refusé ou droit de création requis' using errcode='42501';
  end if;
  select p.id,p.company_id,p.wo,p.equipment_id into v_panne
  from public.pannes p where p.id=p_panne_id and p.company_id=p_company_id;
  if not found then raise exception 'Ordre de travail introuvable ou inaccessible' using errcode='42501'; end if;
  select e.id,e.equipment_tag,e.site_id,e.unit_id,e.service_id
    into v_equipment
  from public.org_equipment e
  where e.id=v_panne.equipment_id and e.company_id=p_company_id and e.is_active=true;
  if not found then raise exception 'Équipement de l’ordre de travail introuvable ou inactif'; end if;
  if p_equipment_id is not null and p_equipment_id<>v_equipment.id then
    raise exception 'L’équipement sélectionné ne correspond pas à l’ordre de travail';
  end if;
  v_site_id:=coalesce(p_site_id,v_equipment.site_id);
  v_unit_id:=coalesce(p_unit_id,v_equipment.unit_id);
  v_service_id:=coalesce(p_service_id,v_equipment.service_id);
  if v_site_id is distinct from v_equipment.site_id
     or v_unit_id is distinct from v_equipment.unit_id
     or v_service_id is distinct from v_equipment.service_id then
    raise exception 'Le périmètre organisationnel ne correspond pas à l’équipement de l’OT' using errcode='42501';
  end if;
  if not private.can_access_spare_part_scope(
    p_company_id,v_site_id,v_unit_id,v_service_id,null,v_equipment.id,'create'
  ) then
    raise exception 'L’ordre de travail est hors de votre affectation organisationnelle' using errcode='42501';
  end if;
  v_request_id:=public.create_spare_part_issue_request(
    p_company_id=>p_company_id,p_request_number=>p_request_number,
    p_lines=>p_lines,p_requested_for=>p_requested_for,p_department=>p_department,
    p_work_order_reference=>v_panne.wo,p_equipment_tag=>v_equipment.equipment_tag,
    p_priority=>p_priority,p_required_date=>p_required_date,p_justification=>p_justification,
    p_site_id=>v_site_id,p_unit_id=>v_unit_id,p_service_id=>v_service_id,
    p_department_id=>null,p_equipment_id=>v_equipment.id,
    p_requested_for_user_id=>p_requested_for_user_id
  );
  insert into public.engineering_stock_work_order_links(company_id,panne_id,spare_part_request_id,created_by)
  values(p_company_id,v_panne.id,v_request_id,auth.uid());
  return v_request_id;
end;
$function$;
