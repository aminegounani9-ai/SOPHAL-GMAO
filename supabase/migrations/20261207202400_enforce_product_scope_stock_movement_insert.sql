drop policy if exists movements_write_scoped on public.stock_movements;

create policy movements_write_scoped
on public.stock_movements
for insert
to authenticated
with check (
  (
    movement_type = any (array['sale','return_out','adjustment_out'])
    and private.has_module_permission(company_id, array['stock','requests','spareParts'], 'issue')
    and private.can_access_warehouse(company_id, warehouse_id, 'issue')
    and private.can_access_product(company_id, product_id, 'issue')
  )
  or
  (
    movement_type = any (array['purchase','return_in','opening','adjustment_in'])
    and private.has_module_permission(company_id, array['stock','inventory'], 'receive')
    and private.can_access_warehouse(company_id, warehouse_id, 'receive')
    and private.can_access_product(company_id, product_id, 'receive')
  )
  or
  (
    movement_type = 'sale'
    and reference_type = 'sale'
    and private.has_module_permission(company_id, array['reports'], 'create')
    and private.has_company_access(company_id, array['owner','admin','manager','sales'])
    and private.can_access_product(company_id, product_id, 'view')
  )
);
