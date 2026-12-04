begin;

-- Remove the module-specific notification and product authorization branches first.
create or replace function private.can_access_notification(
  _company_id uuid, _entity_type text, _entity_id uuid, _permission text default 'view'
)
returns boolean language sql stable security definer set search_path to ''
as $function$
 select private.has_company_access(_company_id,array['owner','admin'])
 or case
  when _entity_type in ('spare_part_request','spare_part_requests') then private.can_access_spare_request(_company_id,_entity_id,_permission)
  when _entity_type='project' then case when _permission='view' then private.can_access_project(_company_id,_entity_id) else private.can_manage_project_action(_company_id,_entity_id,_permission) end
  when _entity_type in ('project_task','task') then exists(select 1 from public.project_tasks t where t.company_id=_company_id and t.id=_entity_id and case when _permission='view' then private.can_access_project(_company_id,t.project_id) else private.can_manage_project_action(_company_id,t.project_id,_permission) end)
  when _entity_type in ('stock_transfer','transfer') then exists(select 1 from public.stock_transfers t where t.company_id=_company_id and t.id=_entity_id and private.has_module_permission(_company_id,array['transfers','stock','reports'],'view') and (private.can_access_warehouse(_company_id,t.source_warehouse_id,_permission) or private.can_access_warehouse(_company_id,t.destination_warehouse_id,_permission)))
  when _entity_type in ('inventory_count','inventory') then exists(select 1 from public.inventory_counts c where c.company_id=_company_id and c.id=_entity_id and private.has_module_permission(_company_id,array['inventory','stock','reports'],'view') and private.can_access_warehouse(_company_id,c.warehouse_id,_permission))
  when _entity_type in ('stock_movement','movement') then exists(select 1 from public.stock_movements m where m.company_id=_company_id and m.id=_entity_id and private.has_module_permission(_company_id,array['stock','inventory','transfers','spareParts','requests','reports'],'view') and private.can_access_warehouse(_company_id,m.warehouse_id,_permission))
  when _entity_type in ('storage_location','location') then exists(select 1 from public.storage_locations l where l.company_id=_company_id and l.id=_entity_id and private.has_module_permission(_company_id,array['locations','warehouses','stock','reports'],'view') and private.can_access_warehouse(_company_id,l.warehouse_id,_permission))
  when _entity_type in ('equipment','org_equipment') then exists(select 1 from public.org_equipment e where e.company_id=_company_id and e.id=_entity_id and private.has_module_permission(_company_id,array['equipment','spareParts'],'view') and private.can_view_org_equipment(_company_id,e.id))
  else false end;
$function$;

create or replace function private.can_access_product(
  _company_id uuid, _product_id uuid, _permission text default 'view'
)
returns boolean language sql stable security definer set search_path to ''
as $function$
 select private.has_company_access(_company_id,array['owner','admin'])
 or (
  exists(select 1 from public.spare_part_unit_assignments a join public.org_units u on u.company_id=a.company_id and u.id=a.unit_id where a.company_id=_company_id and a.product_id=_product_id and private.can_access_spare_part_scope(_company_id,u.site_id,u.id,u.service_id,null,null,_permission))
  and case when _permission='view' then
   exists(select 1 from public.spare_part_details d where d.company_id=_company_id and d.product_id=_product_id and (d.equipment_tag is null or private.can_access_equipment_tag(_company_id,d.equipment_tag,'view')))
   or exists(select 1 from public.spare_part_equipment_compatibility c where c.company_id=_company_id and c.product_id=_product_id and private.can_access_equipment_tag(_company_id,c.equipment_tag,'view'))
   or exists(select 1 from public.stock_movements m where m.company_id=_company_id and m.product_id=_product_id and private.can_access_warehouse(_company_id,m.warehouse_id,'view'))
   or exists(select 1 from public.inventory_count_items i join public.inventory_counts c on c.company_id=i.company_id and c.id=i.count_id where i.company_id=_company_id and i.product_id=_product_id and private.can_access_warehouse(_company_id,c.warehouse_id,'view'))
   or exists(select 1 from public.stock_transfer_items i join public.stock_transfers t on t.company_id=i.company_id and t.id=i.transfer_id where i.company_id=_company_id and i.product_id=_product_id and (private.can_access_warehouse(_company_id,t.source_warehouse_id,'view') or private.can_access_warehouse(_company_id,t.destination_warehouse_id,'view')))
  else
   private.has_any_scope_permission(_company_id,_permission)
   and not exists(select 1 from public.spare_part_details d where d.company_id=_company_id and d.product_id=_product_id and (not private.can_access_spare_part_scope(_company_id,d.site_id,d.unit_id,d.service_id,d.department_id,d.equipment_id,_permission) or (d.equipment_tag is not null and not private.can_manage_equipment_tag(_company_id,d.equipment_tag,_permission))))
   and not exists(select 1 from public.spare_part_equipment_compatibility c where c.company_id=_company_id and c.product_id=_product_id and not private.can_manage_equipment_tag(_company_id,c.equipment_tag,_permission))
   and not exists(select 1 from public.stock_movements m where m.company_id=_company_id and m.product_id=_product_id and not private.can_access_warehouse(_company_id,m.warehouse_id,_permission))
  end
 );
$function$;

-- Remove RLS policies and triggers that depend on the retiring module functions.
drop policy if exists return_items_insert_scoped on public.stock_return_items;
drop policy if exists return_items_read_scoped on public.stock_return_items;
drop policy if exists returns_insert_scoped on public.stock_returns;
drop policy if exists returns_read_scoped on public.stock_returns;
drop trigger if exists stock_lots_validate_relations on public.stock_lots;

drop function if exists private.can_access_stock_return(uuid,uuid,text);
drop function if exists public.create_stock_return(uuid,text,uuid,uuid,jsonb,text,text);
drop function if exists public.register_stock_lot(uuid,uuid,uuid,uuid,text,numeric,numeric,date,date,uuid,text);
drop function if exists public.validate_stock_lot_relations();

-- These columns were audited and had no non-null operational values.
alter table public.spare_part_details drop constraint if exists spare_part_details_preferred_supplier_id_fkey;
alter table public.spare_part_details drop column if exists preferred_supplier_id;
alter table public.products drop column if exists track_lots;
alter table public.stock_movements drop column if exists lot_id;
alter table public.stock_serial_numbers drop column if exists lot_id;

-- All five module tables had zero rows before removal.
drop table if exists public.stock_return_items;
drop table if exists public.stock_returns;
drop table if exists public.stock_lots;
drop table if exists public.spare_part_supplier_quotes;
drop table if exists public.suppliers;

notify pgrst, 'reload schema';
commit;
