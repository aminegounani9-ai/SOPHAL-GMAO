-- Transfer ledger entries must only be created by the protected transfer workflow RPCs.
-- This prevents direct client inserts from fabricating transfer_in / transfer_out stock movements.

DROP POLICY IF EXISTS movements_write_scoped ON public.stock_movements;

CREATE POLICY movements_write_scoped
ON public.stock_movements
FOR INSERT
TO authenticated
WITH CHECK (
  (
    movement_type = ANY (ARRAY['sale'::text, 'return_out'::text, 'adjustment_out'::text])
    AND private.has_module_permission(company_id, ARRAY['stock'::text, 'requests'::text, 'spareParts'::text], 'issue'::text)
    AND private.can_access_warehouse(company_id, warehouse_id, 'issue'::text)
  )
  OR
  (
    movement_type = ANY (ARRAY['purchase'::text, 'return_in'::text, 'opening'::text, 'adjustment_in'::text])
    AND private.has_module_permission(company_id, ARRAY['stock'::text, 'inventory'::text], 'receive'::text)
    AND private.can_access_warehouse(company_id, warehouse_id, 'receive'::text)
  )
  OR
  (
    movement_type = 'sale'::text
    AND reference_type = 'sale'::text
    AND private.has_module_permission(company_id, ARRAY['reports'::text], 'create'::text)
    AND private.has_company_access(company_id, ARRAY['owner'::text, 'admin'::text, 'manager'::text, 'sales'::text])
  )
);
