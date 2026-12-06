CREATE OR REPLACE FUNCTION private.can_view_team_scope(_company_id uuid, _scope_type text, _scope_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$ select exists(select 1 from public.user_scope_assignments a where a.company_id=_company_id and a.user_id=(select auth.uid()) and a.can_view and ( (a.scope_type=_scope_type and a.scope_id=_scope_id) or (_scope_type='site' and a.scope_type='management' and exists(select 1 from public.org_sites s where s.company_id=_company_id and s.id=_scope_id and s.management_id=a.scope_id)) or (_scope_type='service' and ((a.scope_type='site' and exists(select 1 from public.org_services s where s.company_id=_company_id and s.id=_scope_id and s.site_id=a.scope_id)) or (a.scope_type='management' and exists(select 1 from public.org_services s left join public.org_sites st on st.id=s.site_id where s.company_id=_company_id and s.id=_scope_id and (s.management_id=a.scope_id or st.management_id=a.scope_id))))) or (_scope_type='unit' and ((a.scope_type='site' and exists(select 1 from public.org_units u where u.company_id=_company_id and u.id=_scope_id and u.site_id=a.scope_id)) or (a.scope_type='service' and exists(select 1 from public.org_units u where u.company_id=_company_id and u.id=_scope_id and u.service_id=a.scope_id)) or (a.scope_type='department' and exists(select 1 from public.org_units u where u.company_id=_company_id and u.id=_scope_id and u.department_id=a.scope_id)) or (a.scope_type='management' and exists(select 1 from public.org_units u left join public.org_sites st on st.id=u.site_id left join public.org_services sv on sv.id=u.service_id where u.company_id=_company_id and u.id=_scope_id and (st.management_id=a.scope_id or sv.management_id=a.scope_id))))) or (_scope_type='equipment' and ((a.scope_type='site' and exists(select 1 from public.org_equipment e where e.company_id=_company_id and e.id=_scope_id and e.site_id=a.scope_id)) or (a.scope_type='service' and exists(select 1 from public.org_equipment e where e.company_id=_company_id and e.id=_scope_id and e.service_id=a.scope_id)) or (a.scope_type='department' and exists(select 1 from public.org_equipment e where e.company_id=_company_id and e.id=_scope_id and e.department_id=a.scope_id)) or (a.scope_type='unit' and exists(select 1 from public.org_equipment e where e.company_id=_company_id and e.id=_scope_id and e.unit_id=a.scope_id)) or (a.scope_type='management' and exists(select 1 from public.org_equipment e left join public.org_sites st on st.id=e.site_id left join public.org_services sv on sv.id=e.service_id where e.company_id=_company_id and e.id=_scope_id and (st.management_id=a.scope_id or sv.management_id=a.scope_id))))) or (_scope_type='warehouse' and ((a.scope_type='site' and exists(select 1 from public.warehouses w where w.company_id=_company_id and w.id=_scope_id and w.site_id=a.scope_id)) or (a.scope_type='service' and exists(select 1 from public.warehouses w where w.company_id=_company_id and w.id=_scope_id and w.service_id=a.scope_id)) or (a.scope_type='department' and exists(select 1 from public.warehouses w where w.company_id=_company_id and w.id=_scope_id and w.department_id=a.scope_id)) or (a.scope_type='unit' and exists(select 1 from public.warehouses w where w.company_id=_company_id and w.id=_scope_id and w.unit_id=a.scope_id)) or (a.scope_type='equipment' and exists(select 1 from public.warehouses w where w.company_id=_company_id and w.id=_scope_id and w.equipment_id=a.scope_id)) or (a.scope_type='management' and exists(select 1 from public.warehouses w left join public.org_sites st on st.id=w.site_id left join public.org_services sv on sv.id=w.service_id where w.company_id=_company_id and w.id=_scope_id and (st.management_id=a.scope_id or sv.management_id=a.scope_id)))) ) ) ); $function$;

CREATE OR REPLACE FUNCTION private.has_company_access(_company_id uuid, _roles text[] DEFAULT NULL::text[])
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select exists(select 1 from public.company_members m where m.company_id=_company_id and m.user_id=(select auth.uid()) and m.is_active and (_roles is null or m.role=any(_roles)))
$function$;

CREATE OR REPLACE FUNCTION private.is_project_assignee(_project_id uuid, _user_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select exists(select 1 from public.project_tasks pt where pt.project_id=_project_id and pt.assigned_to=_user_id);
$function$;

CREATE OR REPLACE FUNCTION private.list_company_users(p_company_id uuid)
 RETURNS TABLE(user_id uuid, email text, role text, is_active boolean, created_at timestamp with time zone)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare caller_role text;
begin
 if auth.uid() is null then raise exception 'Not authorized' using errcode='42501'; end if;
 select cm.role into caller_role from public.company_members cm where cm.company_id=p_company_id and cm.user_id=auth.uid() and cm.is_active;
 if caller_role is null or caller_role not in ('owner','admin','manager','supervisor','director','project_responsible') then
  raise exception 'Not authorized' using errcode='42501';
 end if;
 if caller_role in ('director','project_responsible') and not exists(
   select 1 from public.projects p where p.company_id=p_company_id and (p.project_manager_id=auth.uid() or p.responsible_user_id=auth.uid())
 ) then raise exception 'Not authorized' using errcode='42501'; end if;
 return query
 select cm.user_id,au.email::text,cm.role,cm.is_active,cm.created_at
 from public.company_members cm join auth.users au on au.id=cm.user_id
 where cm.company_id=p_company_id
 and (
   caller_role in ('owner','admin')
   or (caller_role in ('manager','supervisor') and cm.created_by=auth.uid())
   or (caller_role in ('director','project_responsible') and (
     cm.user_id=auth.uid() or exists(
       select 1 from public.project_team_members tm join public.projects p on p.company_id=tm.company_id and p.id=tm.project_id
       where tm.company_id=p_company_id and tm.user_id=cm.user_id
         and (p.project_manager_id=auth.uid() or p.responsible_user_id=auth.uid())
     )
   ))
 )
 order by cm.created_at desc;
end;
$function$;

CREATE OR REPLACE FUNCTION private.validate_org_hierarchy()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_site uuid; v_unit uuid; v_service uuid; v_department uuid;
begin
  if tg_table_name='org_services' then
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

CREATE OR REPLACE FUNCTION private.validate_project_team_member()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if not exists(select 1 from public.projects p where p.company_id=new.company_id and p.id=new.project_id) then
  raise exception 'Le projet ne correspond pas à cette entreprise.';
 end if;
 if not exists(select 1 from public.company_members cm where cm.company_id=new.company_id and cm.user_id=new.user_id and cm.is_active) then
  raise exception 'Le membre affecté doit être actif dans cette entreprise.';
 end if;
 if not exists(select 1 from public.company_members cm where cm.company_id=new.company_id and cm.user_id=new.assigned_by and cm.is_active) then
  raise exception 'L''auteur de l''affectation doit être un membre actif.';
 end if;
 return new;
end;
$function$;

CREATE OR REPLACE FUNCTION private.validate_scope_assignment()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare valid_scope boolean := false;
begin
 if not exists(select 1 from public.company_members m where m.company_id=new.company_id and m.user_id=new.user_id and m.is_active) then
  raise exception 'L’utilisateur doit être membre actif de cette entreprise.';
 end if;
 case new.scope_type
  when 'management' then select exists(select 1 from public.org_managements x where x.id=new.scope_id and x.company_id=new.company_id) into valid_scope;
  when 'site' then select exists(select 1 from public.org_sites x where x.id=new.scope_id and x.company_id=new.company_id) into valid_scope;
  when 'unit' then select exists(select 1 from public.org_units x where x.id=new.scope_id and x.company_id=new.company_id) into valid_scope;
  when 'service' then select exists(select 1 from public.org_services x where x.id=new.scope_id and x.company_id=new.company_id) into valid_scope;
  when 'department' then select exists(select 1 from public.org_departments x where x.id=new.scope_id and x.company_id=new.company_id) into valid_scope;
  when 'equipment' then select exists(select 1 from public.org_equipment x where x.id=new.scope_id and x.company_id=new.company_id) into valid_scope;
  when 'warehouse' then select exists(select 1 from public.warehouses x where x.id=new.scope_id and x.company_id=new.company_id) into valid_scope;
  else valid_scope:=false;
 end case;
 if not valid_scope then raise exception 'Le périmètre sélectionné est invalide ou appartient à une autre entreprise.'; end if;
 return new;
end;
$function$;

CREATE OR REPLACE FUNCTION private.validate_spare_part_scope_fields()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_site uuid;
  v_unit uuid;
  v_service uuid;
  v_department uuid;
  v_warehouse uuid;
begin
  if new.site_id is not null then
    if not exists(select 1 from public.org_sites s where s.company_id=new.company_id and s.id=new.site_id) then
      raise exception 'Le site sélectionné n''appartient pas à cette société.';
    end if;
  end if;
  if new.unit_id is not null then
    select u.site_id into v_site from public.org_units u where u.company_id=new.company_id and u.id=new.unit_id;
    if not found then raise exception 'L''unité sélectionnée n''appartient pas à cette société.'; end if;
    if new.site_id is null then new.site_id:=v_site;
    elsif new.site_id<>v_site then raise exception 'L''unité ne correspond pas au site sélectionné.'; end if;
  end if;
  if new.service_id is not null then
    select s.site_id,s.unit_id into v_site,v_unit from public.org_services s where s.company_id=new.company_id and s.id=new.service_id;
    if not found then raise exception 'Le service sélectionné n''appartient pas à cette société.'; end if;
    if new.site_id is null then new.site_id:=v_site; elsif new.site_id<>v_site then raise exception 'Le service ne correspond pas au site.'; end if;
    if v_unit is not null then
      if new.unit_id is null then new.unit_id:=v_unit; elsif new.unit_id<>v_unit then raise exception 'Le service ne correspond pas à l''unité.'; end if;
    end if;
  end if;
  if new.department_id is not null then
    select d.site_id,d.unit_id,d.service_id into v_site,v_unit,v_service from public.org_departments d where d.company_id=new.company_id and d.id=new.department_id;
    if not found then raise exception 'Le département sélectionné n''appartient pas à cette société.'; end if;
    if new.site_id is null then new.site_id:=v_site; elsif new.site_id<>v_site then raise exception 'Le département ne correspond pas au site.'; end if;
    if v_unit is not null then
      if new.unit_id is null then new.unit_id:=v_unit; elsif new.unit_id<>v_unit then raise exception 'Le département ne correspond pas à l''unité.'; end if;
    end if;
    if v_service is not null then
      if new.service_id is null then new.service_id:=v_service; elsif new.service_id<>v_service then raise exception 'Le département ne correspond pas au service.'; end if;
    end if;
  end if;
  if new.equipment_id is not null then
    select e.site_id,e.unit_id,e.service_id,e.department_id,e.equipment_tag
      into v_site,v_unit,v_service,v_department,new.equipment_tag
    from public.org_equipment e where e.company_id=new.company_id and e.id=new.equipment_id;
    if not found then raise exception 'L''équipement sélectionné n''appartient pas à cette société.'; end if;
    if new.site_id is null then new.site_id:=v_site; elsif v_site is not null and new.site_id<>v_site then raise exception 'L''équipement ne correspond pas au site.'; end if;
    if new.unit_id is null then new.unit_id:=v_unit; elsif v_unit is not null and new.unit_id<>v_unit then raise exception 'L''équipement ne correspond pas à l''unité.'; end if;
    if new.service_id is null then new.service_id:=v_service; elsif v_service is not null and new.service_id<>v_service then raise exception 'L''équipement ne correspond pas au service.'; end if;
    if new.department_id is null then new.department_id:=v_department; elsif v_department is not null and new.department_id<>v_department then raise exception 'L''équipement ne correspond pas au département.'; end if;
  end if;
  if new.warehouse_id is not null then
    select w.site_id,w.unit_id,w.service_id,w.department_id into v_site,v_unit,v_service,v_department
    from public.warehouses w where w.company_id=new.company_id and w.id=new.warehouse_id;
    if not found then raise exception 'Le magasin sélectionné n''appartient pas à cette société.'; end if;
    if new.site_id is not null and v_site is not null and new.site_id<>v_site then raise exception 'Le magasin ne correspond pas au site de la pièce.'; end if;
    if new.unit_id is not null and v_unit is not null and new.unit_id<>v_unit then raise exception 'Le magasin ne correspond pas à l''unité de la pièce.'; end if;
  end if;
  if new.storage_location_id is not null then
    select l.warehouse_id into v_warehouse from public.storage_locations l
    where l.company_id=new.company_id and l.id=new.storage_location_id;
    if not found then raise exception 'L''emplacement sélectionné n''appartient pas à cette société.'; end if;
    if new.warehouse_id is null then new.warehouse_id:=v_warehouse;
    elsif new.warehouse_id<>v_warehouse then raise exception 'L''emplacement ne correspond pas au magasin sélectionné.'; end if;
  end if;
  return new;
end;
$function$;

CREATE OR REPLACE FUNCTION public.capture_platform_audit_change()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
declare
  v_row jsonb;
  v_company_id uuid;
  v_actor_id uuid;
  v_entity_id text;
begin
  v_actor_id := auth.uid();
  if v_actor_id is null then
    if tg_op = 'DELETE' then return old; else return new; end if;
  end if;

  if tg_op = 'DELETE' then
    v_row := to_jsonb(old);
  else
    v_row := to_jsonb(new);
  end if;

  if tg_table_name = 'companies' then
    v_company_id := nullif(v_row ->> 'id', '')::uuid;
  else
    v_company_id := nullif(v_row ->> 'company_id', '')::uuid;
  end if;
  v_entity_id := coalesce(v_row ->> 'id', v_row ->> 'uuid');

  insert into public.platform_audit_logs (
    company_id, actor_user_id, event_type, action, module,
    entity_id, description, severity, source, metadata
  ) values (
    v_company_id, v_actor_id, 'data_change', lower(tg_op), tg_table_name,
    v_entity_id, tg_table_name || ' ' || lower(tg_op), 'info',
    'database_trigger',
    jsonb_build_object('table_name', tg_table_name, 'record_id', v_entity_id)
  );

  if tg_op = 'DELETE' then return old; else return new; end if;
end;
$function$;

CREATE OR REPLACE FUNCTION public.prevent_negative_stock()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
  v_on_hand numeric;
begin
  if new.movement_type in ('sale','return_out','transfer_out','adjustment_out') then
    perform 1
    from public.products p
    where p.id = new.product_id
      and p.company_id = new.company_id
    for update;

    select coalesce(sum(
      case
        when sm.movement_type in ('opening','purchase','return_in','transfer_in','adjustment_in') then sm.quantity
        when sm.movement_type in ('sale','return_out','transfer_out','adjustment_out') then -sm.quantity
        else 0
      end
    ),0)
    into v_on_hand
    from public.stock_movements sm
    where sm.company_id = new.company_id
      and sm.product_id = new.product_id
      and sm.warehouse_id = new.warehouse_id;

    if new.quantity > v_on_hand then
      raise exception 'Stock insuffisant. Disponible: %, demandé: %', v_on_hand, new.quantity
        using errcode = '23514';
    end if;
  end if;
  return new;
end;
$function$;

CREATE OR REPLACE FUNCTION public.validate_payment_transaction()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v_total numeric(14,2); v_paid numeric(14,2);
begin
 if new.transaction_type='customer_receipt' then
  select s.total into v_total from public.sales s where s.id=new.sale_id and s.company_id=new.company_id for update;
  if not found then raise exception 'Facture client introuvable'; end if;
  select coalesce(sum(p.amount),0) into v_paid from public.payment_transactions p
   where p.company_id=new.company_id and p.sale_id=new.sale_id and p.id is distinct from new.id;
 else
  select po.subtotal into v_total from public.purchase_orders po where po.id=new.purchase_order_id and po.company_id=new.company_id for update;
  if not found then raise exception 'Commande fournisseur introuvable'; end if;
  select coalesce(sum(p.amount),0) into v_paid from public.payment_transactions p
   where p.company_id=new.company_id and p.purchase_order_id=new.purchase_order_id and p.id is distinct from new.id;
 end if;
 if new.amount > greatest(v_total-v_paid,0)+0.005 then
  raise exception 'Le montant dépasse le solde restant (%)', greatest(v_total-v_paid,0);
 end if;
 return new;
end;
$function$;

CREATE OR REPLACE FUNCTION public.validate_stock_lot_relations()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public', 'private'
AS $function$
begin
 if not exists(select 1 from public.products p where p.id=new.product_id and p.company_id=new.company_id) then raise exception 'Article invalide pour cette société'; end if;
 if not exists(select 1 from public.warehouses w where w.id=new.warehouse_id and w.company_id=new.company_id) then raise exception 'Entrepôt invalide pour cette société'; end if;
 if new.location_id is not null and not exists(select 1 from public.storage_locations l where l.id=new.location_id and l.company_id=new.company_id and l.warehouse_id=new.warehouse_id) then raise exception 'Emplacement invalide pour cet entrepôt'; end if;
 if new.supplier_id is not null and not exists(select 1 from public.suppliers s where s.id=new.supplier_id and s.company_id=new.company_id) then raise exception 'Fournisseur invalide pour cette société'; end if;
 if new.expiry_date is not null and new.manufacture_date is not null and new.expiry_date < new.manufacture_date then raise exception 'La date d’expiration précède la date de fabrication'; end if;
 return new;
end $function$;

CREATE OR REPLACE FUNCTION public.validate_storage_location_relations()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public', 'private'
AS $function$
begin
 if not exists(select 1 from public.warehouses w where w.id=new.warehouse_id and w.company_id=new.company_id) then
  raise exception 'Entrepôt invalide pour cette société';
 end if;
 if new.parent_id is not null and not exists(select 1 from public.storage_locations p where p.id=new.parent_id and p.company_id=new.company_id and p.warehouse_id=new.warehouse_id) then
  raise exception 'L’emplacement parent doit appartenir au même entrepôt';
 end if;
 return new;
end $function$;

CREATE OR REPLACE FUNCTION private.can_access_project_management(_company_id uuid, _management_id uuid, _permission text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select private.has_company_access(_company_id,array['owner','admin']);
$function$;

CREATE OR REPLACE FUNCTION private.can_access_project_scope(_company_id uuid, _site_id uuid, _service_id uuid, _department_id uuid, _unit_id uuid, _equipment_id uuid, _permission text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select private.has_company_access(_company_id,array['owner','admin'])
  or exists (
    select 1
    from public.user_scope_assignments a
    where a.company_id=_company_id
      and a.user_id=(select auth.uid())
      and case _permission
        when 'view' then coalesce(a.projects_can_view,a.can_view)
        when 'create' then coalesce(a.projects_can_create,a.can_create)
        when 'edit' then coalesce(a.projects_can_edit,a.can_edit)
        when 'delete' then coalesce(a.projects_can_delete,a.can_delete)
        when 'approve' then coalesce(a.projects_can_approve,a.can_approve)
        else false
      end
      and (
        (a.scope_type='site' and a.scope_id=_site_id)
        or (a.scope_type='service' and a.scope_id=_service_id)
        or (a.scope_type='department' and a.scope_id=_department_id)
        or (a.scope_type='unit' and a.scope_id=_unit_id)
        or (a.scope_type='equipment' and a.scope_id=_equipment_id)
        or (a.scope_type='management' and exists (
          select 1 from public.org_sites s
          where s.company_id=_company_id and s.id=_site_id and s.management_id=a.scope_id
        ))
      )
  );
$function$;

CREATE OR REPLACE FUNCTION private.has_any_scope_permission(_company_id uuid, _permission text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select private.has_company_access(_company_id,array['owner','admin'])
    or exists(
      select 1 from public.user_scope_assignments a
      where a.company_id=_company_id and a.user_id=(select auth.uid())
        and case _permission
          when 'view' then a.can_view
          when 'create' then a.can_create
          when 'edit' then a.can_edit
          when 'delete' then a.can_delete
          when 'approve' then a.can_approve
          when 'issue' then a.can_issue
          when 'receive' then a.can_receive
          when 'transfer' then a.can_transfer
          when 'inventory' then a.can_inventory
          else false
        end
    );
$function$;

CREATE OR REPLACE FUNCTION private.has_module_permission(_company_id uuid, _module_keys text[], _permission text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select private.has_company_access(_company_id, array['owner','admin'])
    or (
      (_permission = 'approve' and private.has_company_access(_company_id, array['director','manager','supervisor']))
      or (_permission = 'issue' and private.has_company_access(_company_id, array['warehouse']))
    )
    or (
      _permission not in ('issue','approve')
      and exists (
        select 1
        from public.user_module_permissions p
        where p.company_id = _company_id
          and p.user_id = (select auth.uid())
          and p.module_key = any(_module_keys)
          and case _permission
            when 'view' then p.can_view
            when 'create' then p.can_create
            when 'edit' then p.can_edit
            when 'delete' then p.can_delete
            when 'receive' then p.can_receive
            when 'transfer' then p.can_transfer
            when 'inventory' then p.can_inventory
            else false
          end
      )
    );
$function$;

CREATE OR REPLACE FUNCTION private.has_scope_assignment(_company_id uuid, _permission text, _management_id uuid, _site_id uuid, _service_id uuid, _department_id uuid, _unit_id uuid, _equipment_id uuid, _warehouse_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select private.has_company_access(_company_id,array['owner','admin'])
    or exists (
      select 1
      from public.user_scope_assignments a
      where a.company_id=_company_id
        and a.user_id=(select auth.uid())
        and case _permission
          when 'view' then a.can_view
          when 'create' then a.can_create
          when 'edit' then a.can_edit
          when 'delete' then a.can_delete
          when 'approve' then a.can_approve
          when 'issue' then a.can_issue
          when 'receive' then a.can_receive
          when 'transfer' then a.can_transfer
          when 'inventory' then a.can_inventory
          else false
        end
        and (
          (a.scope_type='site' and a.scope_id=_site_id)
          or (a.scope_type='service' and a.scope_id=_service_id)
          or (a.scope_type='unit' and a.scope_id=_unit_id)
          or (a.scope_type='equipment' and a.scope_id=_equipment_id)
          or (a.scope_type='warehouse' and a.scope_id=_warehouse_id)
        )
    );
$function$;

CREATE OR REPLACE FUNCTION private.has_user_permission(_company_id uuid, _scope_type text, _scope_id uuid, _permission text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select private.has_company_access(_company_id,array['owner','admin'])
    or exists (
      select 1
      from public.user_scope_assignments a
      where a.company_id=_company_id
        and a.user_id=(select auth.uid())
        and a.scope_type=_scope_type
        and a.scope_id=_scope_id
        and case _permission
          when 'view' then a.can_view
          when 'create' then a.can_create
          when 'edit' then a.can_edit
          when 'delete' then a.can_delete
          when 'approve' then a.can_approve
          when 'issue' then a.can_issue
          when 'receive' then a.can_receive
          when 'transfer' then a.can_transfer
          when 'inventory' then a.can_inventory
          else false
        end
    );
$function$;

CREATE OR REPLACE FUNCTION private.has_user_scope(_company_id uuid, _scope_type text, _scope_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select private.has_company_access(_company_id, array['owner','admin'])
    or exists (
      select 1 from public.user_scope_assignments a
      where a.company_id = _company_id
        and a.user_id = (select auth.uid())
        and a.scope_type = _scope_type
        and a.scope_id = _scope_id
        and a.can_view
    );
$function$;

CREATE OR REPLACE FUNCTION public.create_inventory_count_draft(p_company_id uuid, p_count_number text, p_warehouse_id uuid, p_lines jsonb, p_notes text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v_id uuid; v_line jsonb; v_product uuid; v_counted numeric; v_expected numeric;
begin
 if auth.uid() is null or not private.has_company_access(p_company_id,array['owner','admin','manager','warehouse']) then
  raise exception 'Accès refusé' using errcode='42501';
 end if;
 if nullif(btrim(p_count_number),'') is null or jsonb_typeof(p_lines)<>'array' or jsonb_array_length(p_lines)=0 then
  raise exception 'Inventaire invalide';
 end if;
 if not exists(select 1 from public.warehouses where id=p_warehouse_id and company_id=p_company_id and is_active) then
  raise exception 'Entrepôt invalide';
 end if;
 insert into public.inventory_counts(company_id,count_number,warehouse_id,status,notes,created_by)
 values(p_company_id,btrim(p_count_number),p_warehouse_id,'draft',p_notes,auth.uid()) returning id into v_id;
 for v_line in select value from jsonb_array_elements(p_lines) loop
  v_product := (v_line->>'product_id')::uuid;
  v_counted := (v_line->>'counted_quantity')::numeric;
  if v_counted is null or v_counted<0 or not exists(select 1 from public.products where id=v_product and company_id=p_company_id and is_active) then
   raise exception 'Ligne inventaire invalide';
  end if;
  select coalesce(sum(case
    when movement_type in ('opening','purchase','return_in','transfer_in','adjustment_in') then quantity
    when movement_type in ('sale','return_out','transfer_out','adjustment_out') then -quantity
    else 0 end),0)
  into v_expected from public.stock_movements
  where company_id=p_company_id and product_id=v_product and warehouse_id=p_warehouse_id;
  insert into public.inventory_count_items(company_id,count_id,product_id,expected_quantity,counted_quantity,difference)
  values(p_company_id,v_id,v_product,v_expected,v_counted,v_counted-v_expected);
 end loop;
 return v_id;
end;
$function$;

CREATE OR REPLACE FUNCTION public.create_spare_part_request(p_company_id uuid, p_request_number text, p_lines jsonb, p_requested_for text DEFAULT NULL::text, p_department text DEFAULT NULL::text, p_work_order_reference text DEFAULT NULL::text, p_equipment_tag text DEFAULT NULL::text, p_priority text DEFAULT 'normal'::text, p_required_date date DEFAULT NULL::date, p_justification text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v_id uuid; v_line jsonb; v_product uuid; v_qty numeric; v_wh uuid; v_recipient record;
begin
 if auth.uid() is null or not private.has_company_access(p_company_id,array['owner','admin','manager','warehouse','technician','staff']) then raise exception 'Accès refusé' using errcode='42501'; end if;
 if nullif(btrim(p_request_number),'') is null or jsonb_typeof(p_lines)<>'array' or jsonb_array_length(p_lines)=0 then raise exception 'Demande invalide'; end if;
 if p_priority not in ('low','normal','high','urgent') then raise exception 'Priorité invalide'; end if;
 insert into public.spare_part_requests(company_id,request_number,requested_by,requested_for,department,work_order_reference,equipment_tag,priority,required_date,justification)
 values(p_company_id,btrim(p_request_number),auth.uid(),nullif(btrim(p_requested_for),''),nullif(btrim(p_department),''),nullif(btrim(p_work_order_reference),''),nullif(btrim(p_equipment_tag),''),p_priority,p_required_date,p_justification)
 returning id into v_id;
 for v_line in select value from jsonb_array_elements(p_lines) loop
  v_product:=(v_line->>'product_id')::uuid; v_qty:=(v_line->>'quantity')::numeric;
  v_wh:=nullif(v_line->>'warehouse_id','')::uuid;
  if v_qty<=0 or not exists(select 1 from public.products p where p.id=v_product and p.company_id=p_company_id and p.is_active) then raise exception 'Ligne de demande invalide'; end if;
  if v_wh is not null and not exists(select 1 from public.warehouses w where w.id=v_wh and w.company_id=p_company_id and w.is_active) then raise exception 'Entrepôt invalide'; end if;
  insert into public.spare_part_request_items(company_id,request_id,product_id,warehouse_id,requested_quantity,notes)
  values(p_company_id,v_id,v_product,v_wh,v_qty,nullif(v_line->>'notes',''));
 end loop;
 for v_recipient in select user_id from public.company_members where company_id=p_company_id and is_active and role in ('owner','admin','manager','warehouse') and user_id<>auth.uid() loop
  insert into public.notifications(company_id,recipient_user_id,actor_user_id,notification_type,title,message,entity_type,entity_id)
  values(p_company_id,v_recipient.user_id,auth.uid(),'spare_part_request_new','Nouvelle demande de pièces','Demande '||btrim(p_request_number)||' en attente de traitement.','spare_part_request',v_id);
 end loop;
 return v_id;
end $function$;

CREATE OR REPLACE FUNCTION public.create_stock_return(p_company_id uuid, p_return_number text, p_return_type text, p_warehouse_id uuid, p_customer_id uuid, p_supplier_id uuid, p_lines jsonb, p_reason text DEFAULT NULL::text, p_notes text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v_id uuid; v_line jsonb; v_product uuid; v_qty numeric; v_price numeric; v_movement text;
begin
  if auth.uid() is null or not private.has_company_access(p_company_id) then raise exception 'Accès refusé' using errcode='42501'; end if;
  if p_return_type not in ('customer','supplier') or jsonb_typeof(p_lines)<>'array' or jsonb_array_length(p_lines)=0 then raise exception 'Retour invalide'; end if;
  if not exists(select 1 from public.warehouses where id=p_warehouse_id and company_id=p_company_id and is_active) then raise exception 'Entrepôt invalide'; end if;
  if p_return_type='customer' and p_supplier_id is not null then raise exception 'Fournisseur non autorisé pour un retour client'; end if;
  if p_return_type='supplier' and p_customer_id is not null then raise exception 'Client non autorisé pour un retour fournisseur'; end if;
  if p_customer_id is not null and not exists(select 1 from public.customers where id=p_customer_id and company_id=p_company_id) then raise exception 'Client invalide'; end if;
  if p_supplier_id is not null and not exists(select 1 from public.suppliers where id=p_supplier_id and company_id=p_company_id) then raise exception 'Fournisseur invalide'; end if;
  v_movement:=case when p_return_type='customer' then 'return_in' else 'return_out' end;
  insert into public.stock_returns(company_id,return_number,return_type,warehouse_id,customer_id,supplier_id,reason,notes,created_by)
  values(p_company_id,btrim(p_return_number),p_return_type,p_warehouse_id,p_customer_id,p_supplier_id,p_reason,p_notes,auth.uid()) returning id into v_id;
  for v_line in select value from jsonb_array_elements(p_lines) loop
    v_product:=(v_line->>'product_id')::uuid; v_qty:=(v_line->>'quantity')::numeric; v_price:=coalesce((v_line->>'unit_price')::numeric,0);
    if v_qty<=0 or v_price<0 or not exists(select 1 from public.products where id=v_product and company_id=p_company_id and is_active) then raise exception 'Ligne retour invalide'; end if;
    insert into public.stock_return_items(company_id,return_id,product_id,quantity,unit_price) values(p_company_id,v_id,v_product,v_qty,v_price);
    insert into public.stock_movements(company_id,product_id,warehouse_id,movement_type,quantity,reference_type,reference_id,note,created_by)
    values(p_company_id,v_product,p_warehouse_id,v_movement,v_qty,'stock_return',v_id,'Retour '||btrim(p_return_number),auth.uid());
  end loop;
  return v_id;
end; $function$;

CREATE OR REPLACE FUNCTION public.create_stock_sale(p_company_id uuid, p_customer_id uuid, p_warehouse_id uuid, p_invoice_number text, p_lines jsonb, p_discount numeric DEFAULT 0, p_notes text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
  v_sale_id uuid;
  v_line jsonb;
  v_product_id uuid;
  v_qty numeric;
  v_price numeric;
  v_discount numeric;
  v_subtotal numeric := 0;
  v_total numeric;
begin
  if auth.uid() is null or not private.has_company_access(p_company_id) then
    raise exception 'Accès refusé' using errcode='42501';
  end if;
  if p_invoice_number is null or btrim(p_invoice_number)='' or jsonb_typeof(p_lines)<>'array' or jsonb_array_length(p_lines)=0 then
    raise exception 'Vente invalide';
  end if;
  if p_discount<0 then raise exception 'Remise invalide'; end if;
  if not exists(select 1 from public.warehouses w where w.id=p_warehouse_id and w.company_id=p_company_id and w.is_active) then
    raise exception 'Entrepôt invalide';
  end if;
  if p_customer_id is not null and not exists(select 1 from public.customers c where c.id=p_customer_id and c.company_id=p_company_id) then
    raise exception 'Client invalide';
  end if;
  for v_line in select value from jsonb_array_elements(p_lines) loop
    v_product_id := (v_line->>'product_id')::uuid;
    v_qty := (v_line->>'quantity')::numeric;
    v_price := (v_line->>'unit_price')::numeric;
    v_discount := coalesce((v_line->>'discount')::numeric,0);
    if v_qty<=0 or v_price<0 or v_discount<0 or v_discount>v_qty*v_price
      or not exists(select 1 from public.products p where p.id=v_product_id and p.company_id=p_company_id and p.is_active) then
      raise exception 'Ligne vente invalide';
    end if;
    v_subtotal := v_subtotal + v_qty*v_price-v_discount;
  end loop;
  if p_discount>v_subtotal then raise exception 'Remise supérieure au sous-total'; end if;
  v_total := v_subtotal-p_discount;
  insert into public.sales(company_id,customer_id,invoice_number,status,sale_date,subtotal,discount,total,notes,created_by)
  values(p_company_id,p_customer_id,btrim(p_invoice_number),'completed',now(),v_subtotal,p_discount,v_total,p_notes,auth.uid())
  returning id into v_sale_id;
  for v_line in select value from jsonb_array_elements(p_lines) loop
    v_product_id := (v_line->>'product_id')::uuid;
    v_qty := (v_line->>'quantity')::numeric;
    v_price := (v_line->>'unit_price')::numeric;
    v_discount := coalesce((v_line->>'discount')::numeric,0);
    insert into public.sale_items(company_id,sale_id,product_id,quantity,unit_price,discount,line_total)
    values(p_company_id,v_sale_id,v_product_id,v_qty,v_price,v_discount,v_qty*v_price-v_discount);
    insert into public.stock_movements(company_id,product_id,warehouse_id,movement_type,quantity,reference_type,reference_id,note,created_by)
    values(p_company_id,v_product_id,p_warehouse_id,'sale',v_qty,'sale',v_sale_id,'Vente '||btrim(p_invoice_number),auth.uid());
  end loop;
  return v_sale_id;
end;
$function$;

CREATE OR REPLACE FUNCTION public.create_stock_transfer(p_company_id uuid, p_transfer_number text, p_source_warehouse_id uuid, p_destination_warehouse_id uuid, p_lines jsonb, p_notes text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v_id uuid; v_line jsonb; v_product uuid; v_qty numeric; v_cost numeric;
begin
 if auth.uid() is null or not private.has_company_access(p_company_id,array['owner','admin','manager','warehouse']) then raise exception 'Accès refusé' using errcode='42501'; end if;
 if p_source_warehouse_id=p_destination_warehouse_id then raise exception 'Les entrepôts doivent être différents'; end if;
 if nullif(btrim(p_transfer_number),'') is null or jsonb_typeof(p_lines)<>'array' or jsonb_array_length(p_lines)=0 then raise exception 'Transfert invalide'; end if;
 if not exists(select 1 from public.warehouses where id=p_source_warehouse_id and company_id=p_company_id and is_active)
 or not exists(select 1 from public.warehouses where id=p_destination_warehouse_id and company_id=p_company_id and is_active) then raise exception 'Entrepôt invalide'; end if;
 insert into public.stock_transfers(company_id,transfer_number,source_warehouse_id,destination_warehouse_id,status,notes,created_by)
 values(p_company_id,btrim(p_transfer_number),p_source_warehouse_id,p_destination_warehouse_id,'draft',p_notes,auth.uid()) returning id into v_id;
 for v_line in select value from jsonb_array_elements(p_lines) loop
  v_product:=(v_line->>'product_id')::uuid; v_qty:=(v_line->>'quantity')::numeric; v_cost:=coalesce((v_line->>'unit_cost')::numeric,0);
  if v_qty<=0 or v_cost<0 or not exists(select 1 from public.products where id=v_product and company_id=p_company_id and is_active) then raise exception 'Ligne transfert invalide'; end if;
  insert into public.stock_transfer_items(company_id,transfer_id,product_id,quantity,unit_cost,received_quantity) values(p_company_id,v_id,v_product,v_qty,v_cost,0);
 end loop;
 return v_id;
end $function$;

CREATE OR REPLACE FUNCTION public.list_company_users(p_company_id uuid)
 RETURNS TABLE(user_id uuid, email text, role text, is_active boolean, created_at timestamp with time zone)
 LANGUAGE sql
 SET search_path TO ''
AS $function$ select * from private.list_company_users(p_company_id); $function$;

CREATE OR REPLACE FUNCTION public.list_company_users_with_names(p_company_id uuid)
 RETURNS TABLE(user_id uuid, email text, full_name text, role text, is_active boolean, created_at timestamp with time zone, can_manage boolean)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$ declare caller_role text; begin if auth.uid() is null then raise exception 'Not authorized' using errcode='42501'; end if; select cm.role into caller_role from public.company_members cm where cm.company_id=p_company_id and cm.user_id=auth.uid() and cm.is_active; if caller_role is null or caller_role not in ('owner','admin','director','manager','supervisor') then raise exception 'Not authorized' using errcode='42501'; end if; return query select cm.user_id,au.email::text,coalesce(nullif(trim(au.raw_user_meta_data->>'full_name'),''),nullif(trim(au.raw_user_meta_data->>'name'),''),'Utilisateur')::text,cm.role,cm.is_active,cm.created_at,case when caller_role in ('owner','admin') then cm.user_id<>auth.uid() when caller_role='director' then cm.user_id<>auth.uid() and cm.role in ('manager','supervisor','shift_leader','project_responsible','warehouse','technician','viewer','staff') when caller_role='manager' then cm.user_id<>auth.uid() and cm.role in ('supervisor','shift_leader','project_responsible','warehouse','technician','viewer','staff') when caller_role='supervisor' then cm.user_id<>auth.uid() and cm.role in ('shift_leader','technician','viewer','staff') else false end as can_manage from public.company_members cm join auth.users au on au.id=cm.user_id where cm.company_id=p_company_id and cm.user_id<>auth.uid() and (caller_role in ('owner','admin') or exists(select 1 from public.user_scope_assignments target where target.company_id=cm.company_id and target.user_id=cm.user_id and target.can_view and private.can_view_team_scope(target.company_id,target.scope_type,target.scope_id))) order by cm.created_at desc; end; $function$;

CREATE OR REPLACE FUNCTION public.list_spare_part_requester_scopes(p_company_id uuid)
 RETURNS TABLE(user_id uuid, job_title text, scope_type text, scope_id uuid, can_approve boolean)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if auth.uid() is null or not private.has_company_access(p_company_id) then
    raise exception 'Accès refusé' using errcode='42501';
  end if;
  return query
  select usa.user_id,usa.job_title,usa.scope_type,usa.scope_id,usa.can_approve
  from public.user_scope_assignments usa
  join public.company_members cm on cm.company_id=usa.company_id and cm.user_id=usa.user_id and cm.is_active
  where usa.company_id=p_company_id
    and (
      usa.user_id=(select auth.uid())
      or private.has_company_access(p_company_id,array['owner','admin'])
    );
end;
$function$;

CREATE OR REPLACE FUNCTION public.post_inventory_count(p_company_id uuid, p_count_number text, p_warehouse_id uuid, p_lines jsonb, p_notes text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v_id uuid; v_line jsonb; v_product uuid; v_counted numeric; v_expected numeric; v_diff numeric;
begin
  if auth.uid() is null or not private.has_company_access(p_company_id) then raise exception 'Accès refusé' using errcode='42501'; end if;
  if p_count_number is null or btrim(p_count_number)='' or jsonb_typeof(p_lines)<>'array' or jsonb_array_length(p_lines)=0 then raise exception 'Inventaire invalide'; end if;
  if not exists(select 1 from public.warehouses where id=p_warehouse_id and company_id=p_company_id and is_active) then raise exception 'Entrepôt invalide'; end if;
  insert into public.inventory_counts(company_id,count_number,warehouse_id,notes,created_by)
  values(p_company_id,btrim(p_count_number),p_warehouse_id,p_notes,auth.uid()) returning id into v_id;
  for v_line in select value from jsonb_array_elements(p_lines) loop
    v_product:=(v_line->>'product_id')::uuid; v_counted:=(v_line->>'counted_quantity')::numeric;
    if v_counted<0 or not exists(select 1 from public.products where id=v_product and company_id=p_company_id and is_active) then raise exception 'Ligne inventaire invalide'; end if;
    select coalesce(sum(case when movement_type in ('opening','purchase','return_in','transfer_in','adjustment_in') then quantity else -quantity end),0)
    into v_expected from public.stock_movements where company_id=p_company_id and product_id=v_product and warehouse_id=p_warehouse_id;
    v_diff:=v_counted-v_expected;
    insert into public.inventory_count_items(company_id,count_id,product_id,expected_quantity,counted_quantity,difference)
    values(p_company_id,v_id,v_product,v_expected,v_counted,v_diff);
    if v_diff>0 then
      insert into public.stock_movements(company_id,product_id,warehouse_id,movement_type,quantity,reference_type,reference_id,note,created_by)
      values(p_company_id,v_product,p_warehouse_id,'adjustment_in',v_diff,'inventory_count',v_id,'Écart inventaire '||btrim(p_count_number),auth.uid());
    elsif v_diff<0 then
      insert into public.stock_movements(company_id,product_id,warehouse_id,movement_type,quantity,reference_type,reference_id,note,created_by)
      values(p_company_id,v_product,p_warehouse_id,'adjustment_out',abs(v_diff),'inventory_count',v_id,'Écart inventaire '||btrim(p_count_number),auth.uid());
    end if;
  end loop;
  return v_id;
end; $function$;

CREATE OR REPLACE FUNCTION public.register_stock_lot(p_company_id uuid, p_product_id uuid, p_warehouse_id uuid, p_location_id uuid, p_lot_number text, p_quantity numeric, p_unit_cost numeric DEFAULT 0, p_manufacture_date date DEFAULT NULL::date, p_expiry_date date DEFAULT NULL::date, p_supplier_id uuid DEFAULT NULL::uuid, p_notes text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO 'public', 'private'
AS $function$
declare v_lot_id uuid;
begin
 if auth.uid() is null or not private.has_company_access(p_company_id,array['owner','admin','manager','warehouse']) then
  raise exception 'Accès refusé' using errcode='42501';
 end if;
 if p_lot_number is null or btrim(p_lot_number)='' or p_quantity is null or p_quantity<=0 or coalesce(p_unit_cost,0)<0 then
  raise exception 'Données du lot invalides';
 end if;
 insert into public.stock_lots(company_id,product_id,warehouse_id,location_id,lot_number,manufacture_date,expiry_date,received_quantity,quantity_on_hand,unit_cost,supplier_id,notes)
 values(p_company_id,p_product_id,p_warehouse_id,p_location_id,btrim(p_lot_number),p_manufacture_date,p_expiry_date,p_quantity,p_quantity,coalesce(p_unit_cost,0),p_supplier_id,p_notes)
 returning id into v_lot_id;
 insert into public.stock_movements(company_id,product_id,warehouse_id,location_id,lot_id,movement_type,quantity,unit_cost,reference_type,reference_id,note,created_by)
 values(p_company_id,p_product_id,p_warehouse_id,p_location_id,v_lot_id,'purchase',p_quantity,coalesce(p_unit_cost,0),'stock_lot',v_lot_id,'Réception lot '||btrim(p_lot_number),auth.uid());
 return v_lot_id;
end $function$;

CREATE OR REPLACE FUNCTION public.save_warehouse_configuration(p_company_id uuid, p_warehouse_id uuid, p_service_ids uuid[] DEFAULT '{}'::uuid[], p_unit_ids uuid[] DEFAULT '{}'::uuid[], p_user_ids uuid[] DEFAULT '{}'::uuid[])
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if not private.has_company_access(p_company_id,array['owner','admin']) then
    raise exception 'Accès administrateur requis pour configurer un entrepôt';
  end if;
  if not exists(select 1 from public.warehouses where id=p_warehouse_id and company_id=p_company_id) then
    raise exception 'Entrepôt introuvable';
  end if;
  if exists(select 1 from unnest(coalesce(p_service_ids,'{}'::uuid[])) x(id) where not exists(select 1 from public.org_services s where s.id=x.id and s.company_id=p_company_id)) then
    raise exception 'Service invalide pour cette société';
  end if;
  if exists(select 1 from unnest(coalesce(p_unit_ids,'{}'::uuid[])) x(id) where not exists(select 1 from public.org_units u where u.id=x.id and u.company_id=p_company_id)) then
    raise exception 'Unité invalide pour cette société';
  end if;
  if exists(select 1 from unnest(coalesce(p_user_ids,'{}'::uuid[])) x(id) where not exists(select 1 from public.company_members cm where cm.company_id=p_company_id and cm.user_id=x.id and cm.is_active)) then
    raise exception 'Utilisateur invalide pour cette société';
  end if;
  delete from public.warehouse_service_assignments where company_id=p_company_id and warehouse_id=p_warehouse_id;
  insert into public.warehouse_service_assignments(company_id,warehouse_id,service_id)
    select p_company_id,p_warehouse_id,x from unnest(coalesce(p_service_ids,'{}'::uuid[])) x;
  delete from public.warehouse_unit_assignments where company_id=p_company_id and warehouse_id=p_warehouse_id;
  insert into public.warehouse_unit_assignments(company_id,warehouse_id,unit_id)
    select p_company_id,p_warehouse_id,x from unnest(coalesce(p_unit_ids,'{}'::uuid[])) x;
  delete from public.warehouse_user_access where company_id=p_company_id and warehouse_id=p_warehouse_id;
  insert into public.warehouse_user_access(company_id,warehouse_id,user_id,can_view,can_issue)
    select p_company_id,p_warehouse_id,cm.user_id,true,(cm.role='warehouse')
    from public.company_members cm
    where cm.company_id=p_company_id and cm.user_id=any(coalesce(p_user_ids,'{}'::uuid[])) and cm.is_active;
end;
$function$;

CREATE OR REPLACE FUNCTION private.can_access_equipment_tag(_company_id uuid, _equipment_tag text, _permission text DEFAULT 'view'::text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select private.has_company_access(_company_id,array['owner','admin'])
    or (
      nullif(btrim(_equipment_tag),'') is null
      and private.has_any_scope_permission(_company_id,_permission)
    )
    or exists(
      select 1
      from public.org_equipment e
      left join public.org_units u on u.company_id=e.company_id and u.id=e.unit_id
      left join public.org_departments d on d.company_id=e.company_id and d.id=coalesce(e.department_id,u.department_id)
      left join public.org_services sv on sv.company_id=e.company_id and sv.id=coalesce(e.service_id,d.service_id,u.service_id)
      left join public.org_sites st on st.company_id=e.company_id and st.id=coalesce(e.site_id,d.site_id,u.site_id,sv.site_id)
      where e.company_id=_company_id and e.equipment_tag=_equipment_tag
        and (
          private.has_scope_assignment(
            _company_id,_permission,st.management_id,
            coalesce(e.site_id,d.site_id,u.site_id,sv.site_id),
            coalesce(e.service_id,d.service_id,u.service_id),
            coalesce(e.department_id,u.department_id),
            e.unit_id,e.id,null
          )
          or exists(
            select 1 from public.warehouses w
            where w.company_id=e.company_id and w.equipment_id=e.id
              and private.has_scope_assignment(
                _company_id,_permission,st.management_id,
                coalesce(w.site_id,e.site_id,d.site_id,u.site_id,sv.site_id),
                coalesce(w.service_id,e.service_id,d.service_id,u.service_id),
                coalesce(w.department_id,e.department_id,u.department_id),
                coalesce(w.unit_id,e.unit_id),e.id,w.id
              )
          )
        )
    );
$function$;

CREATE OR REPLACE FUNCTION private.can_access_project(_company_id uuid, _project_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select private.has_company_access(_company_id)
    and exists (
      select 1
      from public.projects p
      where p.company_id = _company_id
        and p.id = _project_id
        and (
          private.has_company_access(_company_id, array['owner','admin'])
          or p.project_manager_id = (select auth.uid())
          or p.responsible_user_id = (select auth.uid())
          or exists (
            select 1
            from public.project_team_members tm
            where tm.company_id = p.company_id
              and tm.project_id = p.id
              and tm.user_id = (select auth.uid())
          )
          or private.can_access_project_scope(p.company_id,p.site_id,p.service_id,p.department_id,p.unit_id,p.equipment_id,'view')
          or private.can_access_project_management(p.company_id,p.management_id,'view')
        )
    );
$function$;

CREATE OR REPLACE FUNCTION private.can_access_spare_part_scope(_company_id uuid, _site_id uuid, _unit_id uuid, _service_id uuid, _department_id uuid, _equipment_id uuid, _permission text DEFAULT 'view'::text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select private.has_scope_assignment(
    _company_id,_permission,st.management_id,
    coalesce(e.site_id,u.site_id,d.site_id,sv.site_id,_site_id),
    coalesce(e.service_id,u.service_id,d.service_id,_service_id),
    coalesce(e.department_id,u.department_id,d.id,_department_id),
    coalesce(e.unit_id,u.id),
    _equipment_id,null
  )
  from (select 1) seed
  left join public.org_equipment e
    on e.company_id=_company_id and e.id=_equipment_id
  left join public.org_units u
    on u.company_id=_company_id and u.id=coalesce(_unit_id,e.unit_id)
  left join public.org_departments d
    on d.company_id=_company_id and d.id=coalesce(e.department_id,u.department_id,_department_id)
  left join public.org_services sv
    on sv.company_id=_company_id and sv.id=coalesce(e.service_id,u.service_id,d.service_id,_service_id)
  left join public.org_sites st
    on st.company_id=_company_id and st.id=coalesce(e.site_id,u.site_id,d.site_id,sv.site_id,_site_id);
$function$;

CREATE OR REPLACE FUNCTION private.can_access_warehouse(_company_id uuid, _warehouse_id uuid, _permission text DEFAULT 'view'::text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select private.has_company_access(_company_id,array['owner','admin'])
   or exists (
     select 1
     from public.warehouse_user_access a
     join public.company_members cm
       on cm.company_id=a.company_id and cm.user_id=a.user_id and cm.is_active
     where a.company_id=_company_id
       and a.warehouse_id=_warehouse_id
       and a.user_id=(select auth.uid())
       and (
         (_permission='view' and a.can_view)
         or (_permission='issue' and a.can_issue and cm.role='warehouse')
       )
   )
   or exists (
     select 1 from public.warehouses w
     where w.company_id=_company_id and w.id=_warehouse_id
       and (
         private.has_user_permission(_company_id,'warehouse',w.id,_permission)
         or (_permission='view' and (
           (w.site_id is not null and private.has_user_permission(_company_id,'site',w.site_id,'view'))
           or (w.service_id is not null and private.has_user_permission(_company_id,'service',w.service_id,'view'))
           or (w.unit_id is not null and private.has_user_permission(_company_id,'unit',w.unit_id,'view'))
           or exists(select 1 from public.warehouse_service_assignments x where x.company_id=_company_id and x.warehouse_id=w.id and private.has_user_permission(_company_id,'service',x.service_id,'view'))
           or exists(select 1 from public.warehouse_unit_assignments x where x.company_id=_company_id and x.warehouse_id=w.id and private.has_user_permission(_company_id,'unit',x.unit_id,'view'))
         ))
       )
   );
$function$;

CREATE OR REPLACE FUNCTION private.can_manage_project_action(_company_id uuid, _project_id uuid, _permission text DEFAULT 'edit'::text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select _permission in ('create','edit','delete','approve')
    and exists (
      select 1 from public.projects p
      where p.company_id=_company_id and p.id=_project_id
        and (
          private.has_company_access(_company_id,array['owner','admin'])
          or private.can_access_project_scope(p.company_id,p.site_id,p.service_id,p.department_id,p.unit_id,p.equipment_id,_permission)
        )
    );
$function$;

CREATE OR REPLACE FUNCTION private.can_manage_warehouse_scope(_company_id uuid, _site_id uuid, _unit_id uuid, _service_id uuid, _department_id uuid, _equipment_id uuid, _permission text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select private.has_company_access(_company_id,array['owner','admin'])
 or case
   when _equipment_id is not null then private.has_user_permission(_company_id,'equipment',_equipment_id,_permission)
   when _unit_id is not null then private.has_user_permission(_company_id,'unit',_unit_id,_permission)
   when _department_id is not null then private.has_user_permission(_company_id,'department',_department_id,_permission)
   when _service_id is not null then private.has_user_permission(_company_id,'service',_service_id,_permission)
   when _site_id is not null then private.has_user_permission(_company_id,'site',_site_id,_permission)
   else private.has_any_scope_permission(_company_id,_permission)
 end;
$function$;

CREATE OR REPLACE FUNCTION private.can_view_org_department(_company_id uuid, _department_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select private.has_company_access(_company_id,array['owner','admin'])
   or private.has_user_permission(_company_id,'department',_department_id,'view')
   or exists(select 1 from public.org_units u where u.company_id=_company_id and u.department_id=_department_id and private.has_user_permission(_company_id,'unit',u.id,'view'))
   or exists(select 1 from public.org_equipment e where e.company_id=_company_id and e.department_id=_department_id and private.has_user_permission(_company_id,'equipment',e.id,'view'))
   or exists(select 1 from public.warehouses w where w.company_id=_company_id and w.department_id=_department_id and private.has_user_permission(_company_id,'warehouse',w.id,'view'));
$function$;

CREATE OR REPLACE FUNCTION private.can_view_org_equipment(_company_id uuid, _equipment_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select exists (
    select 1
    from public.org_equipment e
    left join public.org_units u on u.company_id=e.company_id and u.id=e.unit_id
    left join public.org_departments d on d.company_id=e.company_id and d.id=coalesce(e.department_id,u.department_id)
    left join public.org_services sv on sv.company_id=e.company_id and sv.id=coalesce(e.service_id,d.service_id,u.service_id)
    left join public.org_sites st on st.company_id=e.company_id and st.id=coalesce(e.site_id,d.site_id,u.site_id,sv.site_id)
    where e.company_id=_company_id and e.id=_equipment_id
      and (
        private.has_scope_assignment(
          _company_id,'view',st.management_id,
          coalesce(e.site_id,d.site_id,u.site_id,sv.site_id),
          coalesce(e.service_id,d.service_id,u.service_id),
          coalesce(e.department_id,u.department_id),
          e.unit_id,e.id,null
        )
        or exists(
          select 1 from public.warehouses w
          where w.company_id=e.company_id and w.equipment_id=e.id
            and private.has_scope_assignment(
              _company_id,'view',st.management_id,
              coalesce(w.site_id,e.site_id,d.site_id,u.site_id,sv.site_id),
              coalesce(w.service_id,e.service_id,d.service_id,u.service_id),
              coalesce(w.department_id,e.department_id,u.department_id),
              coalesce(w.unit_id,e.unit_id),e.id,w.id
            )
        )
      )
  );
$function$;

CREATE OR REPLACE FUNCTION private.can_view_org_service(_company_id uuid, _service_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select private.has_company_access(_company_id,array['owner','admin'])
   or private.has_user_permission(_company_id,'service',_service_id,'view')
   or exists(
     select 1 from public.org_services sv
     where sv.company_id=_company_id and sv.id=_service_id
       and private.has_user_permission(_company_id,'site',sv.site_id,'view')
   )
   or exists(select 1 from public.org_units u where u.company_id=_company_id and u.service_id=_service_id and private.has_user_permission(_company_id,'unit',u.id,'view'))
   or exists(select 1 from public.org_equipment e where e.company_id=_company_id and e.service_id=_service_id and private.has_user_permission(_company_id,'equipment',e.id,'view'))
   or exists(select 1 from public.warehouses w where w.company_id=_company_id and w.service_id=_service_id and private.has_user_permission(_company_id,'warehouse',w.id,'view'));
$function$;

CREATE OR REPLACE FUNCTION private.can_view_org_site(_company_id uuid, _site_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select private.has_company_access(_company_id,array['owner','admin'])
   or private.has_user_permission(_company_id,'site',_site_id,'view')
   or exists(select 1 from public.org_services s where s.company_id=_company_id and s.site_id=_site_id and private.has_user_permission(_company_id,'service',s.id,'view'))
   or exists(select 1 from public.org_departments d join public.org_services s on s.company_id=d.company_id and s.id=d.service_id where d.company_id=_company_id and s.site_id=_site_id and private.has_user_permission(_company_id,'department',d.id,'view'))
   or exists(select 1 from public.org_units u where u.company_id=_company_id and u.site_id=_site_id and private.has_user_permission(_company_id,'unit',u.id,'view'))
   or exists(select 1 from public.org_equipment e where e.company_id=_company_id and e.site_id=_site_id and private.has_user_permission(_company_id,'equipment',e.id,'view'))
   or exists(select 1 from public.warehouses w where w.company_id=_company_id and w.site_id=_site_id and private.has_user_permission(_company_id,'warehouse',w.id,'view'));
$function$;

CREATE OR REPLACE FUNCTION private.can_view_org_unit(_company_id uuid, _unit_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select private.has_company_access(_company_id,array['owner','admin'])
   or private.has_user_permission(_company_id,'unit',_unit_id,'view')
   or exists(
     select 1 from public.org_units u
     where u.company_id=_company_id and u.id=_unit_id
       and (
         private.has_user_permission(_company_id,'service',u.service_id,'view')
         or private.has_user_permission(_company_id,'site',u.site_id,'view')
       )
   )
   or exists(select 1 from public.org_equipment e where e.company_id=_company_id and e.unit_id=_unit_id and private.has_user_permission(_company_id,'equipment',e.id,'view'))
   or exists(select 1 from public.warehouses w where w.company_id=_company_id and w.unit_id=_unit_id and private.has_user_permission(_company_id,'warehouse',w.id,'view'));
$function$;

CREATE OR REPLACE FUNCTION private.can_access_purchase_order(_company_id uuid, _order_id uuid, _permission text DEFAULT 'view'::text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select exists(
    select 1 from public.purchase_orders po
    where po.id=_order_id and po.company_id=_company_id and po.warehouse_id is not null
      and private.can_access_warehouse(po.company_id,po.warehouse_id,_permission)
  ) or private.has_company_access(_company_id,array['owner','admin']);
$function$;

CREATE OR REPLACE FUNCTION private.can_access_spare_request(_company_id uuid, _request_id uuid, _permission text DEFAULT 'view'::text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select exists (
    select 1
    from public.spare_part_requests r
    where r.id = _request_id
      and r.company_id = _company_id
      and private.has_module_permission(_company_id, array['requests','spareParts'], _permission)
      and (
        private.has_company_access(_company_id, array['owner','admin'])
        or (
          _permission = 'approve'
          and private.has_company_access(_company_id, array['director','manager','supervisor'])
          and (
            private.has_company_access(_company_id, array['director'])
            or exists (
              select 1 from public.company_members requester
              where requester.company_id = r.company_id
                and requester.user_id = r.requested_by
                and requester.is_active
                and requester.role in ('shift_leader','technician')
            )
          )
          and (
            private.can_access_spare_part_scope(
              r.company_id, r.site_id, r.unit_id, r.service_id,
              r.department_id, r.equipment_id, 'view'
            )
            or exists (
              select 1
              from public.spare_part_request_items i
              where i.company_id = r.company_id
                and i.request_id = r.id
                and i.warehouse_id is not null
                and private.can_access_warehouse(i.company_id, i.warehouse_id, 'view')
            )
          )
        )
        or (
          _permission = 'view'
          and (
            r.requested_by = (select auth.uid())
            or (
              private.can_access_spare_part_scope(
                r.company_id, r.site_id, r.unit_id, r.service_id,
                r.department_id, r.equipment_id, 'view'
              )
              and exists (
                select 1
                from public.spare_part_request_items i
                join public.spare_part_unit_assignments a
                  on a.company_id = i.company_id
                 and a.product_id = i.product_id
                 and a.unit_id = r.unit_id
                where i.company_id = r.company_id
                  and i.request_id = r.id
              )
            )
          )
        )
        or (
          _permission not in ('approve','view')
          and private.can_access_spare_part_scope(
            r.company_id, r.site_id, r.unit_id, r.service_id,
            r.department_id, r.equipment_id, _permission
          )
        )
        or (
          _permission not in ('approve','view')
          and exists (
            select 1
            from public.spare_part_request_items i
            where i.company_id = r.company_id
              and i.request_id = r.id
              and i.warehouse_id is not null
              and private.can_access_warehouse(i.company_id, i.warehouse_id, _permission)
          )
        )
      )
  );
$function$;

CREATE OR REPLACE FUNCTION private.can_access_stock_return(_company_id uuid, _return_id uuid, _permission text DEFAULT 'view'::text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select exists(
    select 1 from public.stock_returns r
    where r.id=_return_id and r.company_id=_company_id
      and (
        private.has_company_access(_company_id,array['owner','admin'])
        or private.can_access_warehouse(_company_id,r.warehouse_id,_permission)
        or (r.return_type='customer' and private.has_company_access(_company_id,array['sales']))
      )
  );
$function$;

CREATE OR REPLACE FUNCTION private.can_access_stock_transfer(_company_id uuid, _transfer_id uuid, _permission text DEFAULT 'view'::text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select exists(
    select 1 from public.stock_transfers t
    where t.id=_transfer_id and t.company_id=_company_id
      and (
        private.has_company_access(_company_id,array['owner','admin'])
        or private.can_access_warehouse(_company_id,t.source_warehouse_id,_permission)
        or private.can_access_warehouse(_company_id,t.destination_warehouse_id,
          case when _permission='view' then 'view' else 'receive' end)
      )
  );
$function$;

CREATE OR REPLACE FUNCTION private.can_manage_equipment_tag(_company_id uuid, _equipment_tag text, _permission text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select private.can_access_equipment_tag(_company_id,_equipment_tag,_permission);
$function$;

CREATE OR REPLACE FUNCTION private.can_manage_project(_company_id uuid, _project_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select private.can_manage_project_action(_company_id,_project_id,'edit');
$function$;

CREATE OR REPLACE FUNCTION public.approve_inventory_count(p_company_id uuid, p_count_id uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_count record; v_item record; v_expected numeric; v_diff numeric;
begin
 if auth.uid() is null then
  raise exception 'Seul un responsable peut valider le rapprochement d’inventaire' using errcode='42501';
 end if;
 if not private.has_module_permission(p_company_id,array['inventory'],'approve') then
  raise exception 'Droit de validation du module Inventaire requis' using errcode='42501';
 end if;
 select * into v_count from public.inventory_counts
 where id=p_count_id and company_id=p_company_id for update;
 if not found or v_count.status<>'draft' then raise exception 'Inventaire introuvable ou déjà validé'; end if;
 if not private.can_access_warehouse(p_company_id,v_count.warehouse_id,'approve') then raise exception 'Droit de validation requis sur cet entrepôt' using errcode='42501'; end if;
 for v_item in select * from public.inventory_count_items where count_id=p_count_id and company_id=p_company_id for update loop
  perform 1 from public.products where id=v_item.product_id and company_id=p_company_id for update;
  select coalesce(sum(case
    when movement_type in ('opening','purchase','return_in','transfer_in','adjustment_in') then quantity
    when movement_type in ('sale','return_out','transfer_out','adjustment_out') then -quantity
    else 0 end),0)
  into v_expected from public.stock_movements
  where company_id=p_company_id and product_id=v_item.product_id and warehouse_id=v_count.warehouse_id;
  v_diff := v_item.counted_quantity-v_expected;
  update public.inventory_count_items set expected_quantity=v_expected,difference=v_diff
  where id=v_item.id and company_id=p_company_id;
  if v_diff>0 then
   insert into public.stock_movements(company_id,product_id,warehouse_id,movement_type,quantity,reference_type,reference_id,note,created_by)
   values(p_company_id,v_item.product_id,v_count.warehouse_id,'adjustment_in',v_diff,'inventory_count',p_count_id,'Écart inventaire '||v_count.count_number,auth.uid());
  elsif v_diff<0 then
   insert into public.stock_movements(company_id,product_id,warehouse_id,movement_type,quantity,reference_type,reference_id,note,created_by)
   values(p_company_id,v_item.product_id,v_count.warehouse_id,'adjustment_out',abs(v_diff),'inventory_count',p_count_id,'Écart inventaire '||v_count.count_number,auth.uid());
  end if;
 end loop;
 update public.inventory_counts set status='posted' where id=p_count_id and company_id=p_company_id;
 return p_count_id;
end
$function$;

CREATE OR REPLACE FUNCTION public.approve_stock_transfer(p_company_id uuid, p_transfer_id uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v record;
begin
 if auth.uid() is null then raise exception 'Approbation réservée au responsable' using errcode='42501'; end if;
 select * into v from public.stock_transfers where id=p_transfer_id and company_id=p_company_id for update;
 if not found or v.status<>'draft' then raise exception 'Transfert introuvable ou déjà traité'; end if;
 if not private.can_access_warehouse(p_company_id,v.source_warehouse_id,'approve') then raise exception 'Droit de validation requis sur le magasin source' using errcode='42501'; end if;
 update public.stock_transfers set status='approved',approved_by=auth.uid(),approved_at=now() where id=p_transfer_id;
 insert into public.notifications(company_id,recipient_user_id,actor_user_id,notification_type,title,message,entity_type,entity_id)
 values(p_company_id,v.created_by,auth.uid(),'stock_transfer_approved','Transfert approuvé','Le transfert '||v.transfer_number||' a été approuvé.','stock_transfer',p_transfer_id);
 return p_transfer_id;
end $function$;

CREATE OR REPLACE FUNCTION public.dispatch_stock_transfer(p_company_id uuid, p_transfer_id uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v record; it record; v_stock numeric;
begin
 if auth.uid() is null then raise exception 'Accès magasin requis' using errcode='42501'; end if;
 select * into v from public.stock_transfers where id=p_transfer_id and company_id=p_company_id for update;
 if not found or v.status<>'approved' then raise exception 'Le transfert doit être approuvé avant expédition'; end if;
 if not private.can_access_warehouse(p_company_id,v.source_warehouse_id,'transfer') then raise exception 'Droit de transfert requis sur le magasin source' using errcode='42501'; end if;
 for it in select * from public.stock_transfer_items where transfer_id=p_transfer_id and company_id=p_company_id for update loop
  select coalesce(sum(case when movement_type in ('opening','purchase','return_in','transfer_in','adjustment_in') then quantity when movement_type in ('sale','return_out','transfer_out','adjustment_out') then -quantity else 0 end),0)
  into v_stock from public.stock_movements where company_id=p_company_id and product_id=it.product_id and warehouse_id=v.source_warehouse_id;
  if v_stock<it.quantity then raise exception 'Stock insuffisant pour le produit %',it.product_id; end if;
  insert into public.stock_movements(company_id,product_id,warehouse_id,movement_type,quantity,unit_cost,reference_type,reference_id,note,created_by)
  values(p_company_id,it.product_id,v.source_warehouse_id,'transfer_out',it.quantity,it.unit_cost,'stock_transfer',p_transfer_id,'Expédition transfert '||v.transfer_number,auth.uid());
 end loop;
 update public.stock_transfers set status='in_transit',dispatched_by=auth.uid(),dispatched_at=now() where id=p_transfer_id;
 insert into public.notifications(company_id,recipient_user_id,actor_user_id,notification_type,title,message,entity_type,entity_id)
 values(p_company_id,v.created_by,auth.uid(),'stock_transfer_dispatched','Transfert expédié','Le transfert '||v.transfer_number||' est en transit.','stock_transfer',p_transfer_id);
 return p_transfer_id;
end $function$;

CREATE OR REPLACE FUNCTION public.issue_spare_part(p_company_id uuid, p_product_id uuid, p_warehouse_id uuid, p_quantity numeric, p_work_order_reference text DEFAULT NULL::text, p_equipment_tag text DEFAULT NULL::text, p_note text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO 'public', 'private'
AS $function$
declare v_id uuid; v_available numeric;
begin
 if auth.uid() is null or not private.can_access_warehouse(p_company_id,p_warehouse_id,'issue') then raise exception 'Accès refusé' using errcode='42501'; end if;
 if p_quantity is null or p_quantity<=0 then raise exception 'Quantité invalide'; end if;
 perform 1 from public.products where id=p_product_id and company_id=p_company_id and is_active for update;
 if not found then raise exception 'Pièce invalide'; end if;
 if not exists(select 1 from public.warehouses where id=p_warehouse_id and company_id=p_company_id and is_active) then raise exception 'Entrepôt invalide'; end if;
 select coalesce(sum(case when movement_type in ('opening','purchase','return_in','transfer_in','adjustment_in') then quantity when movement_type in ('sale','return_out','transfer_out','adjustment_out') then -quantity else 0 end),0)
 into v_available from public.stock_movements where company_id=p_company_id and product_id=p_product_id and warehouse_id=p_warehouse_id;
 if p_quantity>v_available then raise exception 'Stock insuffisant: disponible %, demandé %',v_available,p_quantity; end if;
 insert into public.stock_movements(company_id,product_id,warehouse_id,movement_type,quantity,reference_type,note,created_by)
 values(p_company_id,p_product_id,p_warehouse_id,'adjustment_out',p_quantity,'spare_part_issue',
 concat('Sortie pièce détachée',case when p_work_order_reference is not null then ' · OT '||p_work_order_reference else '' end,case when p_equipment_tag is not null then ' · Equipement '||p_equipment_tag else '' end,case when p_note is not null then ' · '||p_note else '' end),auth.uid())
 returning id into v_id;
 return v_id;
end $function$;

CREATE OR REPLACE FUNCTION public.receive_purchase_order(p_company_id uuid, p_supplier_id uuid, p_warehouse_id uuid, p_order_number text, p_lines jsonb, p_notes text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
  v_order_id uuid;
  v_line jsonb;
  v_product_id uuid;
  v_qty numeric;
  v_cost numeric;
  v_total numeric := 0;
begin
  if auth.uid() is null then
    raise exception 'Accès refusé' using errcode='42501';
  end if;
  if p_order_number is null or btrim(p_order_number)='' or jsonb_typeof(p_lines)<>'array' or jsonb_array_length(p_lines)=0 then
    raise exception 'Commande invalide';
  end if;
  if not private.can_access_warehouse(p_company_id,p_warehouse_id,'receive') or not exists(select 1 from public.warehouses w where w.id=p_warehouse_id and w.company_id=p_company_id and w.is_active) then
    raise exception 'Entrepôt invalide';
  end if;
  if p_supplier_id is not null and not exists(select 1 from public.suppliers s where s.id=p_supplier_id and s.company_id=p_company_id) then
    raise exception 'Fournisseur invalide';
  end if;
  for v_line in select value from jsonb_array_elements(p_lines) loop
    v_qty := (v_line->>'quantity')::numeric;
    v_cost := (v_line->>'unit_cost')::numeric;
    v_product_id := (v_line->>'product_id')::uuid;
    if v_qty<=0 or v_cost<0 or not exists(select 1 from public.products p where p.id=v_product_id and p.company_id=p_company_id and p.is_active) then
      raise exception 'Ligne achat invalide';
    end if;
    v_total := v_total + v_qty*v_cost;
  end loop;
  insert into public.purchase_orders(company_id,warehouse_id,supplier_id,order_number,status,order_date,subtotal,notes,created_by)
  values(p_company_id,p_warehouse_id,p_supplier_id,btrim(p_order_number),'received',current_date,v_total,p_notes,auth.uid())
  returning id into v_order_id;
  for v_line in select value from jsonb_array_elements(p_lines) loop
    v_product_id := (v_line->>'product_id')::uuid;
    v_qty := (v_line->>'quantity')::numeric;
    v_cost := (v_line->>'unit_cost')::numeric;
    insert into public.purchase_order_items(company_id,purchase_order_id,product_id,quantity,received_quantity,unit_cost)
    values(p_company_id,v_order_id,v_product_id,v_qty,v_qty,v_cost);
    insert into public.stock_movements(company_id,product_id,warehouse_id,movement_type,quantity,unit_cost,reference_type,reference_id,note,created_by)
    values(p_company_id,v_product_id,p_warehouse_id,'purchase',v_qty,v_cost,'purchase_order',v_order_id,'Réception commande '||btrim(p_order_number),auth.uid());
  end loop;
  return v_order_id;
end;
$function$;

CREATE OR REPLACE FUNCTION public.receive_stock_transfer(p_company_id uuid, p_transfer_id uuid, p_lines jsonb)
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v record; ln jsonb; it record; q numeric; v_all boolean;
begin
 if auth.uid() is null then raise exception 'Accès magasin requis' using errcode='42501'; end if;
 select * into v from public.stock_transfers where id=p_transfer_id and company_id=p_company_id for update;
 if not found or v.status not in ('in_transit','partially_received') then raise exception 'Transfert non disponible pour réception'; end if;
 if not private.can_access_warehouse(p_company_id,v.destination_warehouse_id,'receive') then raise exception 'Droit de réception requis sur le magasin destination' using errcode='42501'; end if;
 if jsonb_typeof(p_lines)<>'array' or jsonb_array_length(p_lines)=0 then raise exception 'Lignes de réception manquantes'; end if;
 for ln in select value from jsonb_array_elements(p_lines) loop
  select * into it from public.stock_transfer_items where id=(ln->>'item_id')::uuid and transfer_id=p_transfer_id and company_id=p_company_id for update;
  if not found then raise exception 'Ligne transfert introuvable'; end if;
  q:=(ln->>'quantity')::numeric;
  if q<=0 or it.received_quantity+q>it.quantity then raise exception 'Quantité reçue invalide'; end if;
  insert into public.stock_movements(company_id,product_id,warehouse_id,movement_type,quantity,unit_cost,reference_type,reference_id,note,created_by)
  values(p_company_id,it.product_id,v.destination_warehouse_id,'transfer_in',q,it.unit_cost,'stock_transfer',p_transfer_id,'Réception transfert '||v.transfer_number,auth.uid());
  update public.stock_transfer_items set received_quantity=received_quantity+q where id=it.id;
 end loop;
 select bool_and(received_quantity>=quantity) into v_all from public.stock_transfer_items where transfer_id=p_transfer_id and company_id=p_company_id;
 update public.stock_transfers set status=case when coalesce(v_all,false) then 'completed' else 'partially_received' end,
 received_by=auth.uid(),received_at=case when coalesce(v_all,false) then now() else received_at end where id=p_transfer_id;
 insert into public.notifications(company_id,recipient_user_id,actor_user_id,notification_type,title,message,entity_type,entity_id)
 values(p_company_id,v.created_by,auth.uid(),'stock_transfer_received','Réception de transfert','Réception enregistrée pour le transfert '||v.transfer_number||'.','stock_transfer',p_transfer_id);
 return p_transfer_id;
end $function$;

CREATE OR REPLACE FUNCTION public.register_opening_stock(p_company_id uuid, p_product_id uuid, p_warehouse_id uuid, p_location_id uuid, p_quantity numeric, p_unit_cost numeric DEFAULT 0, p_note text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO 'public', 'private'
AS $function$
declare
  v_id uuid;
begin
  if auth.uid() is null or not private.can_access_warehouse(p_company_id, p_warehouse_id, 'receive') then
    raise exception 'Accès réception stock refusé' using errcode = '42501';
  end if;
  if p_quantity is null or p_quantity <= 0 or coalesce(p_unit_cost, 0) < 0 then
    raise exception 'Quantité ou coût initial invalide';
  end if;
  if not exists (
    select 1 from public.products
    where id = p_product_id and company_id = p_company_id and is_active
  ) then
    raise exception 'Pièce invalide';
  end if;
  if not exists (
    select 1 from public.warehouses
    where id = p_warehouse_id and company_id = p_company_id and is_active
  ) then
    raise exception 'Magasin invalide';
  end if;
  if p_location_id is not null and not exists (
    select 1 from public.storage_locations
    where id = p_location_id and company_id = p_company_id
      and warehouse_id = p_warehouse_id and is_active
  ) then
    raise exception 'Emplacement invalide pour ce magasin';
  end if;
  if exists (
    select 1 from public.stock_movements
    where company_id = p_company_id and product_id = p_product_id
      and warehouse_id = p_warehouse_id
  ) then
    raise exception 'Un mouvement existe déjà pour cette pièce dans ce magasin. Utilisez une entrée de stock ou un inventaire.';
  end if;
  insert into public.stock_movements(
    company_id, product_id, warehouse_id, location_id,
    movement_type, quantity, unit_cost, reference_type, note, created_by
  ) values (
    p_company_id, p_product_id, p_warehouse_id, p_location_id,
    'opening', p_quantity, coalesce(p_unit_cost, 0), 'initial_stock',
    coalesce(nullif(btrim(p_note), ''), 'Stock initial lors de la création de la fiche pièce'),
    auth.uid()
  ) returning id into v_id;
  return v_id;
end
$function$;

CREATE OR REPLACE FUNCTION public.reserve_spare_part(p_company_id uuid, p_product_id uuid, p_warehouse_id uuid, p_quantity numeric, p_reservation_number text, p_requested_for text DEFAULT NULL::text, p_work_order_reference text DEFAULT NULL::text, p_required_date date DEFAULT NULL::date, p_notes text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO 'public', 'private'
AS $function$
declare v_on_hand numeric; v_reserved numeric; v_id uuid;
begin
 if auth.uid() is null or not private.can_access_warehouse(p_company_id,p_warehouse_id,'create') then raise exception 'Accès refusé' using errcode='42501'; end if;
 if p_quantity is null or p_quantity<=0 or nullif(btrim(p_reservation_number),'') is null then raise exception 'Réservation invalide'; end if;
 perform 1 from public.products where id=p_product_id and company_id=p_company_id and is_active for update;
 if not found then raise exception 'Pièce invalide'; end if;
 if not exists(select 1 from public.warehouses where id=p_warehouse_id and company_id=p_company_id and is_active) then raise exception 'Entrepôt invalide'; end if;
 select coalesce(sum(case when movement_type in ('opening','purchase','return_in','transfer_in','adjustment_in') then quantity when movement_type in ('sale','return_out','transfer_out','adjustment_out') then -quantity else 0 end),0)
 into v_on_hand from public.stock_movements where company_id=p_company_id and product_id=p_product_id and warehouse_id=p_warehouse_id;
 select coalesce(sum(quantity),0) into v_reserved from public.spare_part_reservations where company_id=p_company_id and product_id=p_product_id and warehouse_id=p_warehouse_id and status='reserved';
 if p_quantity>v_on_hand-v_reserved then raise exception 'Disponible après réservations: %, demandé: %',v_on_hand-v_reserved,p_quantity; end if;
 insert into public.spare_part_reservations(company_id,product_id,warehouse_id,quantity,reservation_number,requested_for,work_order_reference,required_date,notes,created_by)
 values(p_company_id,p_product_id,p_warehouse_id,p_quantity,btrim(p_reservation_number),p_requested_for,p_work_order_reference,p_required_date,p_notes,auth.uid()) returning id into v_id;
 return v_id;
end $function$;

CREATE OR REPLACE FUNCTION public.set_spare_part_physical_stock(p_company_id uuid, p_product_id uuid, p_warehouse_id uuid, p_location_id uuid, p_quantity numeric, p_note text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_current numeric := 0;
  v_difference numeric := 0;
  v_cost numeric := 0;
  v_movement_id uuid;
begin
  if auth.uid() is null then
    raise exception 'Authentification requise' using errcode = '42501';
  end if;
  if p_quantity is null or p_quantity < 0 then
    raise exception 'La quantité physique doit être supérieure ou égale à zéro';
  end if;

  select coalesce(purchase_price, 0)
    into v_cost
  from public.products
  where id = p_product_id and company_id = p_company_id and is_active
  for update;
  if not found then
    raise exception 'Pièce introuvable ou inactive';
  end if;

  if not exists (
    select 1 from public.warehouses
    where id = p_warehouse_id and company_id = p_company_id and is_active
  ) then
    raise exception 'Magasin invalide';
  end if;

  if p_location_id is not null and not exists (
    select 1 from public.storage_locations
    where id = p_location_id and company_id = p_company_id
      and warehouse_id = p_warehouse_id and is_active
  ) then
    raise exception 'Emplacement invalide pour ce magasin';
  end if;

  select coalesce(sum(
    case
      when movement_type in ('opening','purchase','return_in','transfer_in','adjustment_in') then quantity
      when movement_type in ('sale','return_out','transfer_out','adjustment_out') then -quantity
      else 0
    end
  ), 0)
  into v_current
  from public.stock_movements
  where company_id = p_company_id
    and product_id = p_product_id
    and warehouse_id = p_warehouse_id;

  v_difference := p_quantity - v_current;
  if v_difference = 0 then
    return null;
  end if;

  if v_difference > 0 then
    if not private.has_module_permission(p_company_id, array['stock','inventory','transfers'], 'receive')
       or not private.can_access_warehouse(p_company_id, p_warehouse_id, 'receive') then
      raise exception 'Droit de réception requis pour augmenter le stock' using errcode = '42501';
    end if;

    insert into public.stock_movements(
      company_id, product_id, warehouse_id, location_id, movement_type,
      quantity, unit_cost, reference_type, note, created_by
    ) values (
      p_company_id, p_product_id, p_warehouse_id, p_location_id, 'adjustment_in',
      v_difference, v_cost, 'spare_part_physical_stock',
      coalesce(nullif(btrim(p_note), ''), 'Ajustement de la quantité physique depuis la fiche pièce'),
      auth.uid()
    ) returning id into v_movement_id;
  else
    if not private.has_module_permission(p_company_id, array['stock','requests','spareParts'], 'issue')
       or not private.can_access_warehouse(p_company_id, p_warehouse_id, 'issue') then
      raise exception 'Droit de sortie requis pour diminuer le stock' using errcode = '42501';
    end if;

    insert into public.stock_movements(
      company_id, product_id, warehouse_id, location_id, movement_type,
      quantity, unit_cost, reference_type, note, created_by
    ) values (
      p_company_id, p_product_id, p_warehouse_id, p_location_id, 'adjustment_out',
      abs(v_difference), v_cost, 'spare_part_physical_stock',
      coalesce(nullif(btrim(p_note), ''), 'Ajustement de la quantité physique depuis la fiche pièce'),
      auth.uid()
    ) returning id into v_movement_id;
  end if;

  return v_movement_id;
end
$function$;

CREATE OR REPLACE FUNCTION public.update_spare_part_reservation(p_company_id uuid, p_reservation_id uuid, p_action text)
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO 'public', 'private'
AS $function$
declare v record; v_on_hand numeric;
begin
 if auth.uid() is null then raise exception 'Accès refusé' using errcode='42501'; end if;
 if p_action not in ('issue','cancel') then raise exception 'Action invalide'; end if;
 select * into v from public.spare_part_reservations where id=p_reservation_id and company_id=p_company_id for update;
 if not found or v.status<>'reserved' then raise exception 'Réservation introuvable ou déjà traitée'; end if;
 if not private.can_access_warehouse(p_company_id,v.warehouse_id,'issue') then raise exception 'Droit de délivrance requis sur cet entrepôt' using errcode='42501'; end if;
 if p_action='issue' then
  perform 1 from public.products where id=v.product_id and company_id=p_company_id for update;
  select coalesce(sum(case when movement_type in ('opening','purchase','return_in','transfer_in','adjustment_in') then quantity when movement_type in ('sale','return_out','transfer_out','adjustment_out') then -quantity else 0 end),0)
  into v_on_hand from public.stock_movements where company_id=p_company_id and product_id=v.product_id and warehouse_id=v.warehouse_id;
  if v.quantity>v_on_hand then raise exception 'Stock physique insuffisant pour délivrer cette réservation'; end if;
  insert into public.stock_movements(company_id,product_id,warehouse_id,movement_type,quantity,reference_type,reference_id,note,created_by)
  values(p_company_id,v.product_id,v.warehouse_id,'adjustment_out',v.quantity,'spare_part_reservation',v.id,'Sortie réservation '||v.reservation_number||case when v.work_order_reference is not null then ' · OT '||v.work_order_reference else '' end,auth.uid());
  update public.spare_part_reservations set status='issued',updated_at=now() where id=v.id;
 else
  update public.spare_part_reservations set status='cancelled',updated_at=now() where id=v.id;
 end if;
 return v.id;
end $function$;

CREATE OR REPLACE FUNCTION private.can_access_product(_company_id uuid, _product_id uuid, _permission text DEFAULT 'view'::text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select private.has_company_access(_company_id,array['owner','admin'])
   or (
     exists (
       select 1 from public.spare_part_unit_assignments a
       join public.org_units u on u.company_id=a.company_id and u.id=a.unit_id
       where a.company_id=_company_id and a.product_id=_product_id
         and private.can_access_spare_part_scope(_company_id,u.site_id,u.id,u.service_id,null,null,_permission)
     )
     and case when _permission='view' then
       exists (
         select 1 from public.spare_part_details d
         where d.company_id=_company_id and d.product_id=_product_id
           and (d.equipment_tag is null or private.can_access_equipment_tag(_company_id,d.equipment_tag,'view'))
       )
       or exists (
         select 1 from public.spare_part_equipment_compatibility c
         where c.company_id=_company_id and c.product_id=_product_id
           and private.can_access_equipment_tag(_company_id,c.equipment_tag,'view')
       )
       or exists (select 1 from public.stock_movements m where m.company_id=_company_id and m.product_id=_product_id and private.can_access_warehouse(_company_id,m.warehouse_id,'view'))
       or exists (select 1 from public.stock_lots l where l.company_id=_company_id and l.product_id=_product_id and private.can_access_warehouse(_company_id,l.warehouse_id,'view'))
       or exists (
         select 1 from public.purchase_order_items i join public.purchase_orders po on po.company_id=i.company_id and po.id=i.purchase_order_id
         where i.company_id=_company_id and i.product_id=_product_id and private.can_access_warehouse(_company_id,po.warehouse_id,'view')
       )
       or exists (
         select 1 from public.inventory_count_items i join public.inventory_counts c on c.company_id=i.company_id and c.id=i.count_id
         where i.company_id=_company_id and i.product_id=_product_id and private.can_access_warehouse(_company_id,c.warehouse_id,'view')
       )
       or exists (
         select 1 from public.stock_transfer_items i join public.stock_transfers t on t.company_id=i.company_id and t.id=i.transfer_id
         where i.company_id=_company_id and i.product_id=_product_id
           and (private.can_access_warehouse(_company_id,t.source_warehouse_id,'view') or private.can_access_warehouse(_company_id,t.destination_warehouse_id,'view'))
       )
     else
       private.has_any_scope_permission(_company_id,_permission)
       and not exists (
         select 1 from public.spare_part_details d
         where d.company_id=_company_id and d.product_id=_product_id
           and (not private.can_access_spare_part_scope(_company_id,d.site_id,d.unit_id,d.service_id,d.department_id,d.equipment_id,_permission)
             or (d.equipment_tag is not null and not private.can_manage_equipment_tag(_company_id,d.equipment_tag,_permission)))
       )
       and not exists (
         select 1 from public.spare_part_equipment_compatibility c
         where c.company_id=_company_id and c.product_id=_product_id and not private.can_manage_equipment_tag(_company_id,c.equipment_tag,_permission)
       )
       and not exists (
         select 1 from public.stock_movements m
         where m.company_id=_company_id and m.product_id=_product_id and not private.can_access_warehouse(_company_id,m.warehouse_id,_permission)
       )
     end
   );
$function$;

CREATE OR REPLACE FUNCTION public.list_spare_part_requesters(p_company_id uuid)
 RETURNS TABLE(user_id uuid, email text, display_name text, role text, is_active boolean)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if auth.uid() is null or not private.has_company_access(p_company_id) then
    raise exception 'Accès refusé' using errcode='42501';
  end if;

  return query
  select
    cm.user_id,
    au.email::text,
    coalesce(
      nullif(trim(au.raw_user_meta_data->>'full_name'),''),
      nullif(trim(au.raw_user_meta_data->>'name'),''),
      'Utilisateur'
    )::text,
    cm.role,
    cm.is_active
  from public.company_members cm
  join auth.users au on au.id=cm.user_id
  where cm.company_id=p_company_id
    and cm.is_active
    and (
      cm.user_id=(select auth.uid())
      or exists(
        select 1
        from public.spare_part_requests r
        where r.company_id=p_company_id
          and (
            r.requested_by=cm.user_id
            or r.reviewer_id=cm.user_id
            or r.issued_by=cm.user_id
          )
          and private.can_access_spare_request(p_company_id,r.id,'view')
      )
    )
  order by coalesce(
    nullif(trim(au.raw_user_meta_data->>'full_name'),''),
    nullif(trim(au.raw_user_meta_data->>'name'),''),
    au.email
  );
end;
$function$;

CREATE OR REPLACE FUNCTION private.can_access_sale(_company_id uuid, _sale_id uuid, _permission text DEFAULT 'view'::text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select exists(
    select 1 from public.sales s
    where s.company_id=_company_id and s.id=_sale_id
      and private.has_module_permission(_company_id,array['reports'],'view')
      and (
        private.has_company_access(_company_id,array['owner','admin'])
        or (_permission='view' and s.created_by=(select auth.uid()))
        or exists(
          select 1 from public.sale_items si
          where si.company_id=s.company_id and si.sale_id=s.id
            and private.can_access_product(si.company_id,si.product_id,_permission)
        )
      )
  );
$function$;

CREATE OR REPLACE FUNCTION public.create_spare_part_issue_request(p_company_id uuid, p_request_number text, p_lines jsonb, p_requested_for text DEFAULT NULL::text, p_department text DEFAULT NULL::text, p_work_order_reference text DEFAULT NULL::text, p_equipment_tag text DEFAULT NULL::text, p_priority text DEFAULT 'normal'::text, p_required_date date DEFAULT NULL::date, p_justification text DEFAULT NULL::text, p_site_id uuid DEFAULT NULL::uuid, p_unit_id uuid DEFAULT NULL::uuid, p_service_id uuid DEFAULT NULL::uuid, p_department_id uuid DEFAULT NULL::uuid, p_equipment_id uuid DEFAULT NULL::uuid, p_requested_for_user_id uuid DEFAULT NULL::uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
 v_id uuid;
 v_line jsonb;
 v_product uuid;
 v_qty numeric;
 v_wh uuid;
 v_recipient record;
 v_requester_name text;
begin
 if auth.uid() is null or not private.has_company_access(p_company_id) then
  raise exception 'Accès refusé' using errcode='42501';
 end if;
 if not private.has_module_permission(p_company_id,array['requests','spareParts'],'create') then
  raise exception 'Droit de création de demande requis' using errcode='42501';
 end if;
 if not private.can_access_spare_part_scope(p_company_id,p_site_id,p_unit_id,p_service_id,p_department_id,p_equipment_id,'create') then
  raise exception 'La demande est hors de votre affectation organisationnelle' using errcode='42501';
 end if;
 if p_requested_for_user_id is distinct from auth.uid() then
  raise exception 'Le demandeur doit être l’utilisateur connecté' using errcode='42501';
 end if;

 select coalesce(nullif(btrim(u.raw_user_meta_data->>'full_name'),''),nullif(btrim(u.raw_user_meta_data->>'name'),''),'Utilisateur')
 into v_requester_name from auth.users u where u.id=auth.uid();

 if nullif(btrim(p_request_number),'') is null or jsonb_typeof(p_lines)<>'array' or jsonb_array_length(p_lines)=0 then raise exception 'Demande invalide'; end if;
 if p_priority not in ('low','normal','high','urgent') then raise exception 'Priorité invalide'; end if;
 if p_site_id is not null and not exists(select 1 from public.org_sites where id=p_site_id and company_id=p_company_id and is_active) then raise exception 'Site invalide'; end if;
 if p_service_id is not null and not exists(select 1 from public.org_services where id=p_service_id and company_id=p_company_id and is_active and (p_site_id is null or site_id=p_site_id)) then raise exception 'Service hors du site sélectionné'; end if;
 if p_department_id is not null and not exists(select 1 from public.org_departments where id=p_department_id and company_id=p_company_id and is_active and (p_site_id is null or site_id=p_site_id) and (p_service_id is null or service_id=p_service_id)) then raise exception 'Département hors du service sélectionné'; end if;
 if p_unit_id is not null and not exists(select 1 from public.org_units where id=p_unit_id and company_id=p_company_id and is_active and (p_site_id is null or site_id=p_site_id) and (p_service_id is null or service_id=p_service_id) and (p_department_id is null or department_id=p_department_id)) then raise exception 'Unité hors de l’affectation sélectionnée'; end if;
 if p_equipment_id is not null and not exists(select 1 from public.org_equipment where id=p_equipment_id and company_id=p_company_id and is_active and (p_site_id is null or site_id=p_site_id) and (p_service_id is null or service_id=p_service_id) and (p_department_id is null or department_id=p_department_id) and (p_unit_id is null or unit_id=p_unit_id)) then raise exception 'Équipement hors de l’affectation sélectionnée'; end if;
 if not private.has_company_access(p_company_id,array['owner','admin']) and p_unit_id is null then
  raise exception 'Sélectionnez une unité autorisée pour la demande' using errcode='42501';
 end if;

 insert into public.spare_part_requests(company_id,request_number,requested_by,requested_for,requested_for_user_id,department,work_order_reference,equipment_tag,priority,required_date,justification,site_id,unit_id,service_id,department_id,equipment_id)
 values(p_company_id,btrim(p_request_number),auth.uid(),v_requester_name,auth.uid(),nullif(btrim(p_department),''),nullif(btrim(p_work_order_reference),''),nullif(btrim(p_equipment_tag),''),p_priority,p_required_date,p_justification,p_site_id,p_unit_id,p_service_id,p_department_id,p_equipment_id)
 returning id into v_id;

 for v_line in select value from jsonb_array_elements(p_lines) loop
  v_product:=(v_line->>'product_id')::uuid;
  v_qty:=(v_line->>'quantity')::numeric;
  v_wh:=nullif(v_line->>'warehouse_id','')::uuid;
  if v_qty<=0 or not exists(select 1 from public.products p where p.id=v_product and p.company_id=p_company_id and p.is_active) then raise exception 'Ligne de demande invalide'; end if;
  if not private.has_company_access(p_company_id,array['owner','admin']) and not exists(
    select 1 from public.spare_part_unit_assignments a
    join public.org_units u on u.company_id=a.company_id and u.id=a.unit_id
    where a.company_id=p_company_id and a.product_id=v_product and a.unit_id=p_unit_id
      and private.can_access_spare_part_scope(p_company_id,u.site_id,u.id,u.service_id,null,null,'view')
  ) then
    raise exception 'Cette pièce n’est pas affectée à l’unité sélectionnée' using errcode='42501';
  end if;
  if not private.can_access_product(p_company_id,v_product,'view') then raise exception 'Article hors de votre affectation' using errcode='42501'; end if;
  if v_wh is not null and (not exists(select 1 from public.warehouses w where w.id=v_wh and w.company_id=p_company_id and w.is_active) or not private.can_access_warehouse(p_company_id,v_wh,'view')) then raise exception 'Entrepôt hors de votre affectation'; end if;
  insert into public.spare_part_request_items(company_id,request_id,product_id,warehouse_id,requested_quantity,notes)
  values(p_company_id,v_id,v_product,v_wh,v_qty,nullif(v_line->>'notes',''));
 end loop;

 for v_recipient in
  select distinct cm.user_id
  from public.company_members cm
  where cm.company_id=p_company_id and cm.is_active and cm.user_id<>auth.uid()
    and (
      cm.role in ('owner','admin') or (cm.role in ('director','manager','supervisor') and private.can_access_spare_part_scope(p_company_id,p_site_id,p_unit_id,p_service_id,p_department_id,p_equipment_id,'view') and exists (select 1 from public.user_module_permissions mp where mp.company_id=p_company_id and mp.user_id=cm.user_id and mp.module_key in ('requests','spareParts') and mp.can_view))
      or (
        exists (
          select 1 from public.user_scope_assignments usa
          where usa.company_id=p_company_id and usa.user_id=cm.user_id and usa.can_approve
            and (
              (usa.scope_type='site' and usa.scope_id=p_site_id)
              or (usa.scope_type='service' and usa.scope_id=p_service_id)
              or (usa.scope_type='department' and usa.scope_id=p_department_id)
              or (usa.scope_type='unit' and usa.scope_id=p_unit_id)
              or (usa.scope_type='equipment' and usa.scope_id=p_equipment_id)
              or (usa.scope_type='warehouse' and exists(select 1 from public.spare_part_request_items i where i.company_id=p_company_id and i.request_id=v_id and i.warehouse_id=usa.scope_id))
            )
        )
        and exists (select 1 from public.user_module_permissions mp where mp.company_id=p_company_id and mp.user_id=cm.user_id and mp.module_key in ('requests','spareParts') and mp.can_view and mp.can_approve)
      )
    )
 loop
  insert into public.notifications(company_id,recipient_user_id,actor_user_id,notification_type,title,message,entity_type,entity_id)
  values(p_company_id,v_recipient.user_id,auth.uid(),'spare_part_request_new','Nouvelle demande de sortie de pièce',
    'Demande '||btrim(p_request_number)||' : notification pour examen. Approbation finale réservée au Responsable.','spare_part_request',v_id);
 end loop;
 return v_id;
end
$function$;

CREATE OR REPLACE FUNCTION public.process_spare_part_request(p_company_id uuid, p_request_id uuid, p_action text, p_rejection_reason text DEFAULT NULL::text, p_issue_lines jsonb DEFAULT '[]'::jsonb)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
 v_req public.spare_part_requests%rowtype;
 v_item record;
 v_line jsonb;
 v_qty numeric;
 v_total boolean;
 v_wh uuid;
begin
 if auth.uid() is null or not private.has_company_access(p_company_id) then
  raise exception 'Accès refusé' using errcode='42501';
 end if;

 select * into v_req
 from public.spare_part_requests
 where id=p_request_id and company_id=p_company_id
 for update;
 if not found then raise exception 'Demande introuvable'; end if;

 if p_action in ('approve','reject') then
  if not private.can_access_spare_request(p_company_id,p_request_id,'approve') then
   raise exception 'Approbation refusée : module ou affectation insuffisants' using errcode='42501';
  end if;
 elsif p_action='issue' then
  if not private.can_access_spare_request(p_company_id,p_request_id,'issue') then
   raise exception 'Droit de délivrance requis' using errcode='42501';
  end if;
 else
  raise exception 'Action inconnue';
 end if;

 if p_action='approve' then
  if v_req.status<>'submitted' then raise exception 'La demande ne peut plus être approuvée'; end if;
  update public.spare_part_request_items
  set approved_quantity=requested_quantity
  where request_id=p_request_id and company_id=p_company_id;
  update public.spare_part_requests
  set status='approved',reviewer_id=auth.uid(),reviewed_at=now(),updated_at=now()
  where id=p_request_id and company_id=p_company_id;

 elsif p_action='reject' then
  if v_req.status<>'submitted' then raise exception 'La demande ne peut plus être rejetée'; end if;
  if nullif(btrim(p_rejection_reason),'') is null then raise exception 'Motif de refus obligatoire'; end if;
  update public.spare_part_requests
  set status='rejected',reviewer_id=auth.uid(),reviewed_at=now(),
      rejection_reason=p_rejection_reason,updated_at=now()
  where id=p_request_id and company_id=p_company_id;

 elsif p_action='issue' then
  if v_req.status not in ('approved','partially_issued')
     or jsonb_typeof(p_issue_lines)<>'array'
     or jsonb_array_length(p_issue_lines)=0 then
   raise exception 'La demande doit être approuvée avant délivrance';
  end if;

  for v_line in select value from jsonb_array_elements(p_issue_lines) loop
   select * into v_item
   from public.spare_part_request_items
   where id=(v_line->>'item_id')::uuid
     and request_id=p_request_id
     and company_id=p_company_id
   for update;
   if not found then raise exception 'Ligne introuvable'; end if;

   v_qty:=(v_line->>'quantity')::numeric;
   v_wh:=coalesce(nullif(v_line->>'warehouse_id','')::uuid,v_item.warehouse_id);

   if v_qty<=0 or v_item.issued_quantity+v_qty>v_item.approved_quantity then
    raise exception 'Quantité délivrée invalide pour la ligne';
   end if;
   if v_wh is null or not exists(
     select 1 from public.warehouses w
     where w.id=v_wh and w.company_id=p_company_id and w.is_active
   ) then
    raise exception 'Sélectionnez un entrepôt valide pour chaque pièce';
   end if;
   if not private.can_access_warehouse(p_company_id,v_wh,'issue') then
    raise exception 'Vous ne disposez pas du droit de sortie sur cet entrepôt';
   end if;
   if not private.can_access_product(p_company_id,v_item.product_id,'view') then
    raise exception 'Article hors de votre affectation';
   end if;

   perform 1 from public.products
   where id=v_item.product_id and company_id=p_company_id
   for update;

   if (
     select coalesce(sum(
       case
        when movement_type in ('opening','purchase','return_in','transfer_in','adjustment_in') then quantity
        when movement_type in ('sale','return_out','transfer_out','adjustment_out') then -quantity
        else 0
       end
     ),0)
     from public.stock_movements
     where company_id=p_company_id and product_id=v_item.product_id and warehouse_id=v_wh
   )<v_qty then
    raise exception 'Stock insuffisant pour délivrer la quantité demandée';
   end if;

   insert into public.stock_movements(
    company_id,product_id,warehouse_id,movement_type,quantity,
    reference_type,reference_id,note,created_by
   )
   values(
    p_company_id,v_item.product_id,v_wh,'adjustment_out',v_qty,
    'spare_part_request',p_request_id,'Sortie demande '||v_req.request_number,auth.uid()
   );

   update public.spare_part_request_items
   set issued_quantity=issued_quantity+v_qty,warehouse_id=v_wh
   where id=v_item.id;
  end loop;

  select bool_and(issued_quantity>=approved_quantity) into v_total
  from public.spare_part_request_items
  where request_id=p_request_id and company_id=p_company_id;

  update public.spare_part_requests
  set status=case when coalesce(v_total,false) then 'fulfilled' else 'partially_issued' end,
      issued_by=auth.uid(),issued_at=now(),
      completed_at=case when coalesce(v_total,false) then now() else null end,
      updated_at=now()
  where id=p_request_id and company_id=p_company_id;
 end if;

 insert into public.notifications(
  company_id,recipient_user_id,actor_user_id,notification_type,title,message,entity_type,entity_id
 )
 values(
  p_company_id,v_req.requested_by,auth.uid(),'spare_part_request_update',
  'Mise à jour de la demande de sortie',
  'La demande '||v_req.request_number||' a été '||
   case
    when p_action='approve' then 'approuvée'
    when p_action='reject' then 'refusée'
    else 'délivrée par le magasinier'
   end||'.',
  'spare_part_request',p_request_id
 );

 return p_request_id;
end
$function$;

CREATE OR REPLACE FUNCTION private.can_access_notification(_company_id uuid, _entity_type text, _entity_id uuid, _permission text DEFAULT 'view'::text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select private.has_company_access(_company_id,array['owner','admin'])
 or case
  when _entity_type in ('spare_part_request','spare_part_requests') then private.can_access_spare_request(_company_id,_entity_id,_permission)
  when _entity_type='project' then case when _permission='view' then private.can_access_project(_company_id,_entity_id) else private.can_manage_project_action(_company_id,_entity_id,_permission) end
  when _entity_type in ('project_task','task') then exists(
   select 1 from public.project_tasks t where t.company_id=_company_id and t.id=_entity_id
    and case when _permission='view' then private.can_access_project(_company_id,t.project_id) else private.can_manage_project_action(_company_id,t.project_id,_permission) end
  )
  when _entity_type in ('stock_transfer','transfer') then exists(
   select 1 from public.stock_transfers t where t.company_id=_company_id and t.id=_entity_id
    and private.has_module_permission(_company_id,array['transfers','stock','reports'],'view')
    and (private.can_access_warehouse(_company_id,t.source_warehouse_id,_permission) or private.can_access_warehouse(_company_id,t.destination_warehouse_id,_permission))
  )
  when _entity_type in ('inventory_count','inventory') then exists(
   select 1 from public.inventory_counts c where c.company_id=_company_id and c.id=_entity_id
    and private.has_module_permission(_company_id,array['inventory','stock','reports'],'view')
    and private.can_access_warehouse(_company_id,c.warehouse_id,_permission)
  )
  when _entity_type in ('stock_return','return') then
   private.has_module_permission(_company_id,array['stock','requests','spareParts','reports'],'view')
   and private.can_access_stock_return(_company_id,_entity_id,_permission)
  when _entity_type in ('purchase_order','purchase') then exists(
   select 1 from public.purchase_orders p where p.company_id=_company_id and p.id=_entity_id
    and private.has_module_permission(_company_id,array['stock','suppliers','reports'],'view')
    and private.can_access_warehouse(_company_id,p.warehouse_id,_permission)
  )
  when _entity_type in ('sale','sales') then private.can_access_sale(_company_id,_entity_id,_permission)
  when _entity_type in ('stock_movement','movement') then exists(
   select 1 from public.stock_movements m where m.company_id=_company_id and m.id=_entity_id
    and private.has_module_permission(_company_id,array['stock','inventory','transfers','spareParts','requests','reports'],'view')
    and private.can_access_warehouse(_company_id,m.warehouse_id,_permission)
  )
  when _entity_type in ('stock_lot','lot') then exists(
   select 1 from public.stock_lots l where l.company_id=_company_id and l.id=_entity_id
    and private.has_module_permission(_company_id,array['lots','stock','reports'],'view')
    and private.can_access_warehouse(_company_id,l.warehouse_id,_permission)
  )
  when _entity_type in ('storage_location','location') then exists(
   select 1 from public.storage_locations l where l.company_id=_company_id and l.id=_entity_id
    and private.has_module_permission(_company_id,array['locations','warehouses','stock','reports'],'view')
    and private.can_access_warehouse(_company_id,l.warehouse_id,_permission)
  )
  when _entity_type in ('equipment','org_equipment') then exists(
   select 1 from public.org_equipment e where e.company_id=_company_id and e.id=_entity_id
    and private.has_module_permission(_company_id,array['equipment','spareParts'],'view')
    and private.can_view_org_equipment(_company_id,e.id)
  )
  when _entity_type='expense' then exists(
   select 1 from public.expenses e where e.company_id=_company_id and e.id=_entity_id
    and private.has_module_permission(_company_id,array['reports'],'view')
    and e.created_by=(select auth.uid())
  )
  else false
 end;
$function$;
REVOKE ALL ON FUNCTION private.can_view_team_scope(uuid, text, uuid) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION private.can_view_team_scope(uuid, text, uuid) TO authenticated;
REVOKE ALL ON FUNCTION private.has_company_access(uuid, text[]) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION private.has_company_access(uuid, text[]) TO authenticated;
REVOKE ALL ON FUNCTION private.is_project_assignee(uuid, uuid) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION private.is_project_assignee(uuid, uuid) TO authenticated;
REVOKE ALL ON FUNCTION private.list_company_users(uuid) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION private.list_company_users(uuid) TO authenticated;
REVOKE ALL ON FUNCTION private.validate_org_hierarchy() FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION private.validate_org_hierarchy() TO authenticated;
REVOKE ALL ON FUNCTION private.validate_project_team_member() FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION private.validate_project_team_member() TO authenticated;
REVOKE ALL ON FUNCTION private.validate_scope_assignment() FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION private.validate_scope_assignment() TO authenticated;
REVOKE ALL ON FUNCTION private.validate_spare_part_scope_fields() FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION private.validate_spare_part_scope_fields() TO authenticated;
REVOKE ALL ON FUNCTION public.capture_platform_audit_change() FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION public.capture_platform_audit_change() TO authenticated;
REVOKE ALL ON FUNCTION public.prevent_negative_stock() FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION public.prevent_negative_stock() TO authenticated;
REVOKE ALL ON FUNCTION public.validate_payment_transaction() FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION public.validate_payment_transaction() TO authenticated;
REVOKE ALL ON FUNCTION public.validate_stock_lot_relations() FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION public.validate_stock_lot_relations() TO authenticated;
REVOKE ALL ON FUNCTION public.validate_storage_location_relations() FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION public.validate_storage_location_relations() TO authenticated;
REVOKE ALL ON FUNCTION private.can_access_project_management(uuid, uuid, text) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION private.can_access_project_management(uuid, uuid, text) TO authenticated;
REVOKE ALL ON FUNCTION private.can_access_project_scope(uuid, uuid, uuid, uuid, uuid, uuid, text) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION private.can_access_project_scope(uuid, uuid, uuid, uuid, uuid, uuid, text) TO authenticated;
REVOKE ALL ON FUNCTION private.has_any_scope_permission(uuid, text) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION private.has_any_scope_permission(uuid, text) TO authenticated;
REVOKE ALL ON FUNCTION private.has_module_permission(uuid, text[], text) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION private.has_module_permission(uuid, text[], text) TO authenticated;
REVOKE ALL ON FUNCTION private.has_scope_assignment(uuid, text, uuid, uuid, uuid, uuid, uuid, uuid, uuid) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION private.has_scope_assignment(uuid, text, uuid, uuid, uuid, uuid, uuid, uuid, uuid) TO authenticated;
REVOKE ALL ON FUNCTION private.has_user_permission(uuid, text, uuid, text) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION private.has_user_permission(uuid, text, uuid, text) TO authenticated;
REVOKE ALL ON FUNCTION private.has_user_scope(uuid, text, uuid) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION private.has_user_scope(uuid, text, uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.create_inventory_count_draft(uuid, text, uuid, jsonb, text) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION public.create_inventory_count_draft(uuid, text, uuid, jsonb, text) TO authenticated;
REVOKE ALL ON FUNCTION public.create_spare_part_request(uuid, text, jsonb, text, text, text, text, text, date, text) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION public.create_spare_part_request(uuid, text, jsonb, text, text, text, text, text, date, text) TO authenticated;
REVOKE ALL ON FUNCTION public.create_stock_return(uuid, text, text, uuid, uuid, uuid, jsonb, text, text) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION public.create_stock_return(uuid, text, text, uuid, uuid, uuid, jsonb, text, text) TO authenticated;
REVOKE ALL ON FUNCTION public.create_stock_sale(uuid, uuid, uuid, text, jsonb, numeric, text) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION public.create_stock_sale(uuid, uuid, uuid, text, jsonb, numeric, text) TO authenticated;
REVOKE ALL ON FUNCTION public.create_stock_transfer(uuid, text, uuid, uuid, jsonb, text) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION public.create_stock_transfer(uuid, text, uuid, uuid, jsonb, text) TO authenticated;
REVOKE ALL ON FUNCTION public.list_company_users(uuid) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION public.list_company_users(uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.list_company_users_with_names(uuid) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION public.list_company_users_with_names(uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.list_spare_part_requester_scopes(uuid) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION public.list_spare_part_requester_scopes(uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.post_inventory_count(uuid, text, uuid, jsonb, text) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION public.post_inventory_count(uuid, text, uuid, jsonb, text) TO authenticated;
REVOKE ALL ON FUNCTION public.register_stock_lot(uuid, uuid, uuid, uuid, text, numeric, numeric, date, date, uuid, text) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION public.register_stock_lot(uuid, uuid, uuid, uuid, text, numeric, numeric, date, date, uuid, text) TO authenticated;
REVOKE ALL ON FUNCTION public.save_warehouse_configuration(uuid, uuid, uuid[], uuid[], uuid[]) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION public.save_warehouse_configuration(uuid, uuid, uuid[], uuid[], uuid[]) TO authenticated;
REVOKE ALL ON FUNCTION private.can_access_equipment_tag(uuid, text, text) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION private.can_access_equipment_tag(uuid, text, text) TO authenticated;
REVOKE ALL ON FUNCTION private.can_access_project(uuid, uuid) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION private.can_access_project(uuid, uuid) TO authenticated;
REVOKE ALL ON FUNCTION private.can_access_spare_part_scope(uuid, uuid, uuid, uuid, uuid, uuid, text) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION private.can_access_spare_part_scope(uuid, uuid, uuid, uuid, uuid, uuid, text) TO authenticated;
REVOKE ALL ON FUNCTION private.can_access_warehouse(uuid, uuid, text) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION private.can_access_warehouse(uuid, uuid, text) TO authenticated;
REVOKE ALL ON FUNCTION private.can_manage_project_action(uuid, uuid, text) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION private.can_manage_project_action(uuid, uuid, text) TO authenticated;
REVOKE ALL ON FUNCTION private.can_manage_warehouse_scope(uuid, uuid, uuid, uuid, uuid, uuid, text) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION private.can_manage_warehouse_scope(uuid, uuid, uuid, uuid, uuid, uuid, text) TO authenticated;
REVOKE ALL ON FUNCTION private.can_view_org_department(uuid, uuid) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION private.can_view_org_department(uuid, uuid) TO authenticated;
REVOKE ALL ON FUNCTION private.can_view_org_equipment(uuid, uuid) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION private.can_view_org_equipment(uuid, uuid) TO authenticated;
REVOKE ALL ON FUNCTION private.can_view_org_service(uuid, uuid) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION private.can_view_org_service(uuid, uuid) TO authenticated;
REVOKE ALL ON FUNCTION private.can_view_org_site(uuid, uuid) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION private.can_view_org_site(uuid, uuid) TO authenticated;
REVOKE ALL ON FUNCTION private.can_view_org_unit(uuid, uuid) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION private.can_view_org_unit(uuid, uuid) TO authenticated;
REVOKE ALL ON FUNCTION private.can_access_purchase_order(uuid, uuid, text) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION private.can_access_purchase_order(uuid, uuid, text) TO authenticated;
REVOKE ALL ON FUNCTION private.can_access_spare_request(uuid, uuid, text) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION private.can_access_spare_request(uuid, uuid, text) TO authenticated;
REVOKE ALL ON FUNCTION private.can_access_stock_return(uuid, uuid, text) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION private.can_access_stock_return(uuid, uuid, text) TO authenticated;
REVOKE ALL ON FUNCTION private.can_access_stock_transfer(uuid, uuid, text) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION private.can_access_stock_transfer(uuid, uuid, text) TO authenticated;
REVOKE ALL ON FUNCTION private.can_manage_equipment_tag(uuid, text, text) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION private.can_manage_equipment_tag(uuid, text, text) TO authenticated;
REVOKE ALL ON FUNCTION private.can_manage_project(uuid, uuid) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION private.can_manage_project(uuid, uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.approve_inventory_count(uuid, uuid) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION public.approve_inventory_count(uuid, uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.approve_stock_transfer(uuid, uuid) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION public.approve_stock_transfer(uuid, uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.dispatch_stock_transfer(uuid, uuid) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION public.dispatch_stock_transfer(uuid, uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.issue_spare_part(uuid, uuid, uuid, numeric, text, text, text) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION public.issue_spare_part(uuid, uuid, uuid, numeric, text, text, text) TO authenticated;
REVOKE ALL ON FUNCTION public.receive_purchase_order(uuid, uuid, uuid, text, jsonb, text) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION public.receive_purchase_order(uuid, uuid, uuid, text, jsonb, text) TO authenticated;
REVOKE ALL ON FUNCTION public.receive_stock_transfer(uuid, uuid, jsonb) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION public.receive_stock_transfer(uuid, uuid, jsonb) TO authenticated;
REVOKE ALL ON FUNCTION public.register_opening_stock(uuid, uuid, uuid, uuid, numeric, numeric, text) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION public.register_opening_stock(uuid, uuid, uuid, uuid, numeric, numeric, text) TO authenticated;
REVOKE ALL ON FUNCTION public.reserve_spare_part(uuid, uuid, uuid, numeric, text, text, text, date, text) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION public.reserve_spare_part(uuid, uuid, uuid, numeric, text, text, text, date, text) TO authenticated;
REVOKE ALL ON FUNCTION public.set_spare_part_physical_stock(uuid, uuid, uuid, uuid, numeric, text) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION public.set_spare_part_physical_stock(uuid, uuid, uuid, uuid, numeric, text) TO authenticated;
REVOKE ALL ON FUNCTION public.update_spare_part_reservation(uuid, uuid, text) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION public.update_spare_part_reservation(uuid, uuid, text) TO authenticated;
REVOKE ALL ON FUNCTION private.can_access_product(uuid, uuid, text) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION private.can_access_product(uuid, uuid, text) TO authenticated;
REVOKE ALL ON FUNCTION public.list_spare_part_requesters(uuid) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION public.list_spare_part_requesters(uuid) TO authenticated;
REVOKE ALL ON FUNCTION private.can_access_sale(uuid, uuid, text) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION private.can_access_sale(uuid, uuid, text) TO authenticated;
REVOKE ALL ON FUNCTION public.create_spare_part_issue_request(uuid, text, jsonb, text, text, text, text, text, date, text, uuid, uuid, uuid, uuid, uuid, uuid) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION public.create_spare_part_issue_request(uuid, text, jsonb, text, text, text, text, text, date, text, uuid, uuid, uuid, uuid, uuid, uuid) TO authenticated;
REVOKE ALL ON FUNCTION public.process_spare_part_request(uuid, uuid, text, text, jsonb) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION public.process_spare_part_request(uuid, uuid, text, text, jsonb) TO authenticated;
REVOKE ALL ON FUNCTION private.can_access_notification(uuid, text, uuid, text) FROM PUBLIC, anon; GRANT EXECUTE ON FUNCTION private.can_access_notification(uuid, text, uuid, text) TO authenticated;