-- Remove Achats, Ventes, Dépenses, Paiements and Clients from SOPHAL GMAO.
-- Their seven tables were audited and contained zero rows before this migration.
-- Keep suppliers, products, stock movements, stock requests, stock transfers and inventory.

begin;

create or replace function private.can_access_notification(
  _company_id uuid, _entity_type text, _entity_id uuid, _permission text default 'view'
) returns boolean language sql stable security definer set search_path to '' as $$
 select private.has_company_access(_company_id,array['owner','admin'])
 or case
  when _entity_type in ('spare_part_request','spare_part_requests') then private.can_access_spare_request(_company_id,_entity_id,_permission)
  when _entity_type='project' then case when _permission='view' then private.can_access_project(_company_id,_entity_id) else private.can_manage_project_action(_company_id,_entity_id,_permission) end
  when _entity_type in ('project_task','task') then exists(select 1 from public.project_tasks t where t.company_id=_company_id and t.id=_entity_id and case when _permission='view' then private.can_access_project(_company_id,t.project_id) else private.can_manage_project_action(_company_id,t.project_id,_permission) end)
  when _entity_type in ('stock_transfer','transfer') then exists(select 1 from public.stock_transfers t where t.company_id=_company_id and t.id=_entity_id and private.has_module_permission(_company_id,array['transfers','stock','reports'],'view') and (private.can_access_warehouse(_company_id,t.source_warehouse_id,_permission) or private.can_access_warehouse(_company_id,t.destination_warehouse_id,_permission)))
  when _entity_type in ('inventory_count','inventory') then exists(select 1 from public.inventory_counts c where c.company_id=_company_id and c.id=_entity_id and private.has_module_permission(_company_id,array['inventory','stock','reports'],'view') and private.can_access_warehouse(_company_id,c.warehouse_id,_permission))
  when _entity_type in ('stock_return','return') then private.has_module_permission(_company_id,array['stock','requests','spareParts','reports'],'view') and private.can_access_stock_return(_company_id,_entity_id,_permission)
  when _entity_type in ('stock_movement','movement') then exists(select 1 from public.stock_movements m where m.company_id=_company_id and m.id=_entity_id and private.has_module_permission(_company_id,array['stock','inventory','transfers','spareParts','requests','reports'],'view') and private.can_access_warehouse(_company_id,m.warehouse_id,_permission))
  when _entity_type in ('stock_lot','lot') then exists(select 1 from public.stock_lots l where l.company_id=_company_id and l.id=_entity_id and private.has_module_permission(_company_id,array['lots','stock','reports'],'view') and private.can_access_warehouse(_company_id,l.warehouse_id,_permission))
  when _entity_type in ('storage_location','location') then exists(select 1 from public.storage_locations l where l.company_id=_company_id and l.id=_entity_id and private.has_module_permission(_company_id,array['locations','warehouses','stock','reports'],'view') and private.can_access_warehouse(_company_id,l.warehouse_id,_permission))
  when _entity_type in ('equipment','org_equipment') then exists(select 1 from public.org_equipment e where e.company_id=_company_id and e.id=_entity_id and private.has_module_permission(_company_id,array['equipment','spareParts'],'view') and private.can_view_org_equipment(_company_id,e.id))
  else false end;
$$;

create or replace function private.can_access_product(
  _company_id uuid, _product_id uuid, _permission text default 'view'
) returns boolean language sql stable security definer set search_path to '' as $$
 select private.has_company_access(_company_id,array['owner','admin'])
 or (exists(select 1 from public.spare_part_unit_assignments a join public.org_units u on u.company_id=a.company_id and u.id=a.unit_id where a.company_id=_company_id and a.product_id=_product_id and private.can_access_spare_part_scope(_company_id,u.site_id,u.id,u.service_id,null,null,_permission))
 and case when _permission='view' then
  exists(select 1 from public.spare_part_details d where d.company_id=_company_id and d.product_id=_product_id and (d.equipment_tag is null or private.can_access_equipment_tag(_company_id,d.equipment_tag,'view')))
  or exists(select 1 from public.spare_part_equipment_compatibility c where c.company_id=_company_id and c.product_id=_product_id and private.can_access_equipment_tag(_company_id,c.equipment_tag,'view'))
  or exists(select 1 from public.stock_movements m where m.company_id=_company_id and m.product_id=_product_id and private.can_access_warehouse(_company_id,m.warehouse_id,'view'))
  or exists(select 1 from public.stock_lots l where l.company_id=_company_id and l.product_id=_product_id and private.can_access_warehouse(_company_id,l.warehouse_id,'view'))
  or exists(select 1 from public.inventory_count_items i join public.inventory_counts c on c.company_id=i.company_id and c.id=i.count_id where i.company_id=_company_id and i.product_id=_product_id and private.can_access_warehouse(_company_id,c.warehouse_id,'view'))
  or exists(select 1 from public.stock_transfer_items i join public.stock_transfers t on t.company_id=i.company_id and t.id=i.transfer_id where i.company_id=_company_id and i.product_id=_product_id and (private.can_access_warehouse(_company_id,t.source_warehouse_id,'view') or private.can_access_warehouse(_company_id,t.destination_warehouse_id,'view')))
 else private.has_any_scope_permission(_company_id,_permission)
  and not exists(select 1 from public.spare_part_details d where d.company_id=_company_id and d.product_id=_product_id and (not private.can_access_spare_part_scope(_company_id,d.site_id,d.unit_id,d.service_id,d.department_id,d.equipment_id,_permission) or (d.equipment_tag is not null and not private.can_manage_equipment_tag(_company_id,d.equipment_tag,_permission))))
  and not exists(select 1 from public.spare_part_equipment_compatibility c where c.company_id=_company_id and c.product_id=_product_id and not private.can_manage_equipment_tag(_company_id,c.equipment_tag,_permission))
  and not exists(select 1 from public.stock_movements m where m.company_id=_company_id and m.product_id=_product_id and not private.can_access_warehouse(_company_id,m.warehouse_id,_permission))
 end);
$$;

create or replace function private.can_access_stock_return(
  _company_id uuid, _return_id uuid, _permission text default 'view'
) returns boolean language sql stable security definer set search_path to '' as $$
 select exists(select 1 from public.stock_returns r where r.id=_return_id and r.company_id=_company_id and (private.has_company_access(_company_id,array['owner','admin']) or private.can_access_warehouse(_company_id,r.warehouse_id,_permission)));
$$;

do $$
declare p record;
begin
 for p in select schemaname,tablename,policyname from pg_policies
  where schemaname='public' and tablename in ('customers','expenses','payment_transactions','purchase_orders','purchase_order_items','sales','sale_items')
 loop execute format('drop policy if exists %I on %I.%I',p.policyname,p.schemaname,p.tablename); end loop;
end $$;

drop function if exists public.create_stock_return(uuid,text,text,uuid,uuid,uuid,jsonb,text,text);
alter table public.stock_returns drop constraint if exists stock_returns_check,
 drop constraint if exists stock_returns_return_type_check, drop column if exists customer_id;
alter table public.stock_returns add constraint stock_returns_supplier_only_check check (return_type='supplier');

create or replace function public.create_stock_return(
 p_company_id uuid,p_return_number text,p_warehouse_id uuid,p_supplier_id uuid,
 p_lines jsonb,p_reason text default null,p_notes text default null
) returns uuid language plpgsql set search_path to '' as $$
declare v_id uuid; v_line jsonb; v_product uuid; v_qty numeric; v_price numeric;
begin
 if auth.uid() is null or not private.has_company_access(p_company_id) then raise exception 'Accès refusé' using errcode='42501'; end if;
 if p_return_number is null or btrim(p_return_number)='' or jsonb_typeof(p_lines)<>'array' or jsonb_array_length(p_lines)=0 then raise exception 'Retour fournisseur invalide'; end if;
 if not exists(select 1 from public.warehouses where id=p_warehouse_id and company_id=p_company_id and is_active) then raise exception 'Entrepôt invalide'; end if;
 if p_supplier_id is not null and not exists(select 1 from public.suppliers where id=p_supplier_id and company_id=p_company_id) then raise exception 'Fournisseur invalide'; end if;
 insert into public.stock_returns(company_id,return_number,return_type,warehouse_id,supplier_id,reason,notes,created_by)
 values(p_company_id,btrim(p_return_number),'supplier',p_warehouse_id,p_supplier_id,p_reason,p_notes,auth.uid()) returning id into v_id;
 for v_line in select value from jsonb_array_elements(p_lines) loop
  v_product:=(v_line->>'product_id')::uuid; v_qty:=(v_line->>'quantity')::numeric; v_price:=coalesce((v_line->>'unit_price')::numeric,0);
  if v_qty<=0 or v_price<0 or not exists(select 1 from public.products where id=v_product and company_id=p_company_id and is_active) then raise exception 'Ligne retour invalide'; end if;
  insert into public.stock_return_items(company_id,return_id,product_id,quantity,unit_price) values(p_company_id,v_id,v_product,v_qty,v_price);
  insert into public.stock_movements(company_id,product_id,warehouse_id,movement_type,quantity,reference_type,reference_id,note,created_by)
  values(p_company_id,v_product,p_warehouse_id,'return_out',v_qty,'stock_return',v_id,'Retour fournisseur '||btrim(p_return_number),auth.uid());
 end loop;
 return v_id;
end; $$;

drop trigger if exists payment_transaction_balance_guard on public.payment_transactions;
drop function if exists public.validate_payment_transaction();
drop function if exists public.create_stock_sale(uuid,uuid,uuid,text,jsonb,numeric,text);
drop function if exists public.receive_purchase_order(uuid,uuid,uuid,text,jsonb,text);
drop function if exists private.can_access_sale(uuid,uuid,text);
drop function if exists private.can_access_purchase_order(uuid,uuid,text);

drop table if exists public.sale_items;
drop table if exists public.sales;
drop table if exists public.purchase_order_items;
drop table if exists public.purchase_orders;
drop table if exists public.payment_transactions;
drop table if exists public.expenses;
drop table if exists public.customers;

notify pgrst, 'reload schema';
commit;
