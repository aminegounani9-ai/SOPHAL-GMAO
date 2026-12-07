
-- Request rows belong to the request's organizational scope. Product assignment is
-- not a prerequisite for reading a request that is already in the user's unit.
CREATE OR REPLACE FUNCTION private.can_access_spare_request(
  _company_id uuid, _request_id uuid, _permission text DEFAULT 'view'
) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO ''
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM public.spare_part_requests r
    WHERE r.id=_request_id AND r.company_id=_company_id
      AND (
        private.has_module_permission(_company_id,ARRAY['requests','spareParts'],_permission)
        OR (_permission='view' AND private.has_module_permission(_company_id,ARRAY['engRequests'],'view'))
      )
      AND (
        private.has_company_access(_company_id,ARRAY['owner','admin'])
        OR (
          _permission='approve'
          AND private.has_company_access(_company_id,ARRAY['director','manager','supervisor'])
          AND (
            private.has_company_access(_company_id,ARRAY['director'])
            OR EXISTS (SELECT 1 FROM public.company_members requester
              WHERE requester.company_id=r.company_id AND requester.user_id=r.requested_by
                AND requester.is_active AND requester.role IN ('shift_leader','technician'))
          )
          AND (
            private.can_access_spare_part_scope(r.company_id,r.site_id,r.unit_id,r.service_id,r.department_id,r.equipment_id,'view')
            OR EXISTS (SELECT 1 FROM public.spare_part_request_items i
              WHERE i.company_id=r.company_id AND i.request_id=r.id AND i.warehouse_id IS NOT NULL
                AND private.can_access_warehouse(i.company_id,i.warehouse_id,'view'))
          )
        )
        OR (
          _permission='view'
          AND (
            r.requested_by=(SELECT auth.uid())
            OR private.can_access_spare_part_scope(
              r.company_id,r.site_id,r.unit_id,r.service_id,r.department_id,r.equipment_id,'view'
            )
          )
        )
        OR (
          _permission NOT IN ('approve','view')
          AND private.can_access_spare_part_scope(
            r.company_id,r.site_id,r.unit_id,r.service_id,r.department_id,r.equipment_id,_permission
          )
        )
        OR (
          _permission NOT IN ('approve','view')
          AND EXISTS (SELECT 1 FROM public.spare_part_request_items i
            WHERE i.company_id=r.company_id AND i.request_id=r.id AND i.warehouse_id IS NOT NULL
              AND private.can_access_warehouse(i.company_id,i.warehouse_id,_permission))
        )
      )
  );
$function$;

-- Once the parent request is in scope, its item rows are in the same scope.
DROP POLICY IF EXISTS spare_part_request_items_read_scoped ON public.spare_part_request_items;
CREATE POLICY spare_part_request_items_read_scoped ON public.spare_part_request_items
FOR SELECT TO authenticated
USING (private.can_access_spare_request(company_id,request_id,'view'));

-- Let Engineering / Requests see product identity only when it is referenced by
-- a request visible in the user's assigned unit, even if no spare_part_unit_assignment
-- row was created for that specific request line.
DROP POLICY IF EXISTS products_read_scoped ON public.products;
CREATE POLICY products_read_scoped ON public.products
FOR SELECT TO authenticated
USING (
  private.has_module_permission(company_id,ARRAY['products','spareParts','stock','requests','inventory','transfers','equipment','reports','lots','engParts','engRequests'],'view')
  AND (
    private.can_access_product(company_id,id,'view')
    OR EXISTS (
      SELECT 1
      FROM public.spare_part_request_items i
      WHERE i.company_id=products.company_id AND i.product_id=products.id
        AND private.can_access_spare_request(i.company_id,i.request_id,'view')
    )
  )
);
NOTIFY pgrst,'reload schema';

