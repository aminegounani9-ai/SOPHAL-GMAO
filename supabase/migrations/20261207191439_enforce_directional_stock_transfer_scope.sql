CREATE OR REPLACE FUNCTION private.can_access_stock_transfer(
  _company_id uuid,
  _transfer_id uuid,
  _permission text DEFAULT 'view'::text
)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $function$
  SELECT EXISTS (
    SELECT 1
    FROM public.stock_transfers t
    WHERE t.id = _transfer_id
      AND t.company_id = _company_id
      AND (
        private.has_company_access(_company_id, ARRAY['owner','admin'])
        OR CASE _permission
          WHEN 'view' THEN
            private.can_access_warehouse(_company_id,t.source_warehouse_id,'view')
            OR private.can_access_warehouse(_company_id,t.destination_warehouse_id,'view')
          WHEN 'approve' THEN
            private.can_access_warehouse(_company_id,t.source_warehouse_id,'approve')
          WHEN 'transfer' THEN
            private.can_access_warehouse(_company_id,t.source_warehouse_id,'transfer')
          WHEN 'receive' THEN
            private.can_access_warehouse(_company_id,t.destination_warehouse_id,'receive')
          ELSE false
        END
      )
  );
$function$;

REVOKE EXECUTE ON FUNCTION private.can_access_stock_transfer(uuid,uuid,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.can_access_stock_transfer(uuid,uuid,text) TO authenticated;
