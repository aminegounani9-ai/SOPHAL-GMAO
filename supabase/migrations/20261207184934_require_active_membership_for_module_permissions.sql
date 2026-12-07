CREATE OR REPLACE FUNCTION private.has_module_permission(
  _company_id uuid,
  _module_keys text[],
  _permission text
)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $function$
  SELECT private.has_company_access(_company_id)
    AND (
      private.has_company_access(_company_id, ARRAY['owner','admin'])
      OR (
        (_permission = 'approve' AND private.has_company_access(_company_id, ARRAY['director','manager','supervisor']))
        OR (_permission = 'issue' AND private.has_company_access(_company_id, ARRAY['warehouse']))
      )
      OR (
        _permission NOT IN ('issue','approve')
        AND EXISTS (
          SELECT 1
          FROM public.user_module_permissions p
          WHERE p.company_id = _company_id
            AND p.user_id = (SELECT auth.uid())
            AND p.module_key = ANY(_module_keys)
            AND CASE _permission
              WHEN 'view' THEN p.can_view
              WHEN 'create' THEN p.can_create
              WHEN 'edit' THEN p.can_edit
              WHEN 'delete' THEN p.can_delete
              WHEN 'receive' THEN p.can_receive
              WHEN 'transfer' THEN p.can_transfer
              WHEN 'inventory' THEN p.can_inventory
              ELSE false
            END
        )
      )
    );
$function$;
