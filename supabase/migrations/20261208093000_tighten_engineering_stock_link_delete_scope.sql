-- Tighten deletion of Engineering ↔ Stock Pro work-order links.
-- Keep existing role gate, and additionally require module + request + equipment scope.
-- This only changes authorization; no operational rows are modified.
DROP POLICY IF EXISTS engineering_stock_work_order_links_delete
  ON public.engineering_stock_work_order_links;

CREATE POLICY engineering_stock_work_order_links_delete
  ON public.engineering_stock_work_order_links
  FOR DELETE
  TO authenticated
  USING (
    private.has_company_role(company_id, ARRAY['owner','admin','manager']::text[])
    AND private.has_module_permission(
      company_id,
      ARRAY['engRequests','engBreakdowns','requests','spareParts']::text[],
      'delete'
    )
    AND private.can_access_spare_request(
      company_id,
      spare_part_request_id,
      'delete'
    )
    AND EXISTS (
      SELECT 1
      FROM public.pannes p
      WHERE p.company_id = engineering_stock_work_order_links.company_id
        AND p.id = engineering_stock_work_order_links.panne_id
        AND private.can_access_equipment_tag(
          p.company_id,
          p.machine,
          'delete'
        )
    )
  );

COMMENT ON POLICY engineering_stock_work_order_links_delete
  ON public.engineering_stock_work_order_links
  IS 'Deletion requires an authorized management role, delete permission for Engineering/Stock requests, and scoped access to both the request and work-order equipment.';
