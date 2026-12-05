-- Enforce tenant-safe relationships for the Engineering <-> Warehouse lifecycle.
-- Preflight: all non-null references were checked against same-company parent rows.
-- Existing records are preserved; no rows are deleted or rewritten by this migration.
-- The one previously unlinked STR-0010 compatibility row was matched by exact tag/name/model
-- and linked to its existing org_equipment UUID before this migration.

do $$
declare t text;
begin
  foreach t in array array[
    'products','warehouses','storage_locations','spare_part_requests','stock_transfers',
    'inventory_counts','org_equipment','org_units','org_services','org_sites','org_departments',
    'spare_part_equipment_compatibility','spare_part_repair_cycles','spare_part_details',
    'engineering_part_refs','pannes'
  ] loop
    execute format('create unique index if not exists %I on public.%I(company_id,id)', 'ux_'||t||'_company_id_id', t);
  end loop;
end $$;

do $$
declare r record;
begin
  for r in
    select * from (values
      ('spare_part_equipment_compatibility','product_id','products','fk_spare_compat_company_product'),
      ('spare_part_equipment_compatibility','equipment_id','org_equipment','fk_spare_compat_company_equipment'),
      ('spare_part_equipment_compatibility','unit_id','org_units','fk_spare_compat_company_unit'),
      ('spare_part_request_items','request_id','spare_part_requests','fk_request_items_company_request'),
      ('spare_part_request_items','product_id','products','fk_request_items_company_product'),
      ('spare_part_request_items','warehouse_id','warehouses','fk_request_items_company_warehouse'),
      ('stock_balances','product_id','products','fk_stock_balances_company_product'),
      ('stock_balances','warehouse_id','warehouses','fk_stock_balances_company_warehouse'),
      ('stock_movements','product_id','products','fk_stock_movements_company_product'),
      ('stock_movements','warehouse_id','warehouses','fk_stock_movements_company_warehouse'),
      ('stock_movements','location_id','storage_locations','fk_stock_movements_company_location'),
      ('stock_transfer_items','transfer_id','stock_transfers','fk_transfer_items_company_transfer'),
      ('stock_transfer_items','product_id','products','fk_transfer_items_company_product'),
      ('inventory_count_items','count_id','inventory_counts','fk_inventory_items_company_count'),
      ('inventory_count_items','product_id','products','fk_inventory_items_company_product'),
      ('spare_part_unit_assignments','product_id','products','fk_spare_unit_company_product'),
      ('spare_part_unit_assignments','unit_id','org_units','fk_spare_unit_company_unit'),
      ('warehouse_unit_assignments','warehouse_id','warehouses','fk_wh_unit_company_warehouse'),
      ('warehouse_unit_assignments','unit_id','org_units','fk_wh_unit_company_unit'),
      ('warehouse_service_assignments','warehouse_id','warehouses','fk_wh_service_company_warehouse'),
      ('warehouse_service_assignments','service_id','org_services','fk_wh_service_company_service'),
      ('warehouse_user_access','warehouse_id','warehouses','fk_wh_user_company_warehouse'),
      ('engineering_part_refs','product_id','products','fk_eng_part_company_product'),
      ('spare_part_repair_cycles','product_id','products','fk_repair_company_product'),
      ('engineering_stock_work_order_links','panne_id','pannes','fk_eng_link_company_panne'),
      ('engineering_stock_work_order_links','spare_part_request_id','spare_part_requests','fk_eng_link_company_request'),
      ('spare_part_details','product_id','products','fk_spare_details_company_product'),
      ('spare_part_details','warehouse_id','warehouses','fk_spare_details_company_warehouse'),
      ('spare_part_details','storage_location_id','storage_locations','fk_spare_details_company_location'),
      ('spare_part_details','equipment_id','org_equipment','fk_spare_details_company_equipment'),
      ('spare_part_details','site_id','org_sites','fk_spare_details_company_site'),
      ('spare_part_details','unit_id','org_units','fk_spare_details_company_unit'),
      ('spare_part_details','service_id','org_services','fk_spare_details_company_service'),
      ('spare_part_details','department_id','org_departments','fk_spare_details_company_department')
    ) as x(child_table,child_column,parent_table,constraint_name)
  loop
    if not exists (select 1 from pg_constraint where conname=r.constraint_name and conrelid=to_regclass('public.'||r.child_table)) then
      execute format(
        'alter table public.%I add constraint %I foreign key (company_id,%I) references public.%I(company_id,id) on update cascade on delete restrict not valid',
        r.child_table,r.constraint_name,r.child_column,r.parent_table
      );
    end if;
    execute format('alter table public.%I validate constraint %I',r.child_table,r.constraint_name);
  end loop;
end $$;

-- Parent/child hierarchy for storage locations is constrained within the same company.
do $$
begin
  if not exists (select 1 from pg_constraint where conname='fk_storage_locations_company_parent' and conrelid='public.storage_locations'::regclass) then
    alter table public.storage_locations add constraint fk_storage_locations_company_parent
      foreign key(company_id,parent_id) references public.storage_locations(company_id,id)
      on update cascade on delete restrict not valid;
  end if;
  alter table public.storage_locations validate constraint fk_storage_locations_company_parent;
end $$;
