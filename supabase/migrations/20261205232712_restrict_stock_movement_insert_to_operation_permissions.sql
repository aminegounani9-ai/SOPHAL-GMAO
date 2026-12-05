DROP POLICY IF EXISTS movements_write_scoped ON public.stock_movements;

CREATE POLICY movements_write_scoped
ON public.stock_movements
FOR INSERT
TO authenticated
WITH CHECK (
  (
    reference_type = 'stock_transfer'
    AND movement_type = 'transfer_out'
    AND private.has_module_permission(company_id, ARRAY['transfers']::text[], 'transfer')
    AND private.can_access_warehouse(company_id, warehouse_id, 'transfer')
  )
  OR (
    movement_type IN ('sale', 'return_out', 'adjustment_out')
    AND private.has_module_permission(company_id, ARRAY['stock', 'requests', 'spareParts']::text[], 'issue')
    AND private.can_access_warehouse(company_id, warehouse_id, 'issue')
  )
  OR (
    movement_type IN ('purchase', 'return_in', 'transfer_in', 'opening', 'adjustment_in')
    AND private.has_module_permission(company_id, ARRAY['stock', 'inventory', 'transfers']::text[], 'receive')
    AND private.can_access_warehouse(company_id, warehouse_id, 'receive')
  )
  OR (
    movement_type = 'sale'
    AND reference_type = 'sale'
    AND private.has_module_permission(company_id, ARRAY['reports']::text[], 'create')
    AND private.has_company_access(company_id, ARRAY['owner', 'admin', 'manager', 'sales']::text[])
  )
);