-- Complete warehouse, catalogue and request-to-organization relationship constraints.
-- Preflight read-only joins on the production tenant returned zero orphan references
-- for all non-null links covered by this migration. Existing records are preserved.

create unique index if not exists ux_product_categories_company_id_id on public.product_categories(company_id,id);

do $$
declare r record;
begin
  for r in
    select * from (values
      ('products','category_id','product_categories','fk_products_company_category'),
      ('product_categories','parent_id','product_categories','fk_categories_company_parent'),
      ('inventory_counts','warehouse_id','warehouses','fk_inventory_counts_company_warehouse'),
      ('spare_part_reservations','product_id','products','fk_reservations_company_product'),
      ('spare_part_reservations','warehouse_id','warehouses','fk_reservations_company_warehouse'),
      ('stock_serial_numbers','product_id','products','fk_serials_company_product'),
      ('stock_serial_numbers','warehouse_id','warehouses','fk_serials_company_warehouse'),
      ('stock_serial_numbers','location_id','storage_locations','fk_serials_company_location'),
      ('stock_transfers','source_warehouse_id','warehouses','fk_transfers_company_source'),
      ('stock_transfers','destination_warehouse_id','warehouses','fk_transfers_company_destination'),
      ('storage_locations','warehouse_id','warehouses','fk_locations_company_warehouse'),
      ('warehouses','site_id','org_sites','fk_warehouses_company_site'),
      ('warehouses','unit_id','org_units','fk_warehouses_company_unit'),
      ('warehouses','service_id','org_services','fk_warehouses_company_service'),
      ('warehouses','department_id','org_departments','fk_warehouses_company_department'),
      ('warehouses','equipment_id','org_equipment','fk_warehouses_company_equipment'),
      ('spare_part_requests','site_id','org_sites','fk_requests_company_site'),
      ('spare_part_requests','unit_id','org_units','fk_requests_company_unit'),
      ('spare_part_requests','service_id','org_services','fk_requests_company_service'),
      ('spare_part_requests','department_id','org_departments','fk_requests_company_department'),
      ('spare_part_requests','equipment_id','org_equipment','fk_requests_company_equipment')
    ) as x(child_table,child_column,parent_table,constraint_name)
  loop
    if not exists (select 1 from pg_constraint where conname=r.constraint_name and conrelid=to_regclass('public.'||r.child_table)) then
      execute format(
        'alter table public.%I add constraint %I foreign key(company_id,%I) references public.%I(company_id,id) on update cascade on delete restrict not valid',
        r.child_table,r.constraint_name,r.child_column,r.parent_table
      );
    end if;
    execute format('alter table public.%I validate constraint %I',r.child_table,r.constraint_name);
  end loop;
end $$;
