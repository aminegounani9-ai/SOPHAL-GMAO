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
 if not private.has_company_access(p_company_id) then
  raise exception 'Adhésion active à la société requise' using errcode='42501';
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
  if not private.has_company_access(p_company_id) then
    raise exception 'Adhésion active à la société requise' using errcode = '42501';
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

CREATE OR REPLACE FUNCTION public.list_company_users_with_names(p_company_id uuid)
RETURNS TABLE(user_id uuid, email text, full_name text, role text, is_active boolean, created_at timestamp with time zone, can_manage boolean)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
declare caller_role text;
begin
 if auth.uid() is null then
  raise exception 'Not authorized' using errcode='42501';
 end if;
 select cm.role into caller_role
 from public.company_members cm
 where cm.company_id=p_company_id and cm.user_id=auth.uid() and cm.is_active;

 if caller_role is null or (
   caller_role not in ('owner','admin','director','manager','supervisor')
   and not (
     caller_role='project_responsible'
     and exists (
       select 1 from public.projects p
       where p.company_id=p_company_id
         and (p.project_manager_id=auth.uid() or p.responsible_user_id=auth.uid())
     )
   )
 ) then
  raise exception 'Not authorized' using errcode='42501';
 end if;

 return query
 select cm.user_id,au.email::text,
   coalesce(nullif(trim(au.raw_user_meta_data->>'full_name'),''),nullif(trim(au.raw_user_meta_data->>'name'),''),'Utilisateur')::text,
   cm.role,cm.is_active,cm.created_at,
   case
     when caller_role in ('owner','admin') then cm.user_id<>auth.uid()
     when caller_role='director' then cm.user_id<>auth.uid() and cm.role in ('manager','supervisor','shift_leader','project_responsible','warehouse','technician','viewer','staff')
     when caller_role='manager' then cm.user_id<>auth.uid() and cm.role in ('supervisor','shift_leader','project_responsible','warehouse','technician','viewer','staff')
     when caller_role='supervisor' then cm.user_id<>auth.uid() and cm.role in ('shift_leader','technician','viewer','staff')
     else false
   end as can_manage
 from public.company_members cm
 join auth.users au on au.id=cm.user_id
 where cm.company_id=p_company_id
   and cm.user_id<>auth.uid()
   and (
     caller_role in ('owner','admin')
     or exists (
       select 1 from public.user_scope_assignments target
       where target.company_id=cm.company_id
         and target.user_id=cm.user_id
         and target.can_view
         and private.can_view_team_scope(target.company_id,target.scope_type,target.scope_id)
     )
     or (
       caller_role='project_responsible'
       and exists (
         select 1
         from public.project_team_members ptm
         join public.projects p on p.company_id=ptm.company_id and p.id=ptm.project_id
         where ptm.company_id=p_company_id
           and ptm.user_id=cm.user_id
           and (p.project_manager_id=auth.uid() or p.responsible_user_id=auth.uid())
       )
     )
   )
 order by cm.created_at desc;
end;
$function$;
