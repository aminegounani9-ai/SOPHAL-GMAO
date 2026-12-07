-- Require an active company membership for every scoped permission grant.
-- Prevent inactive historical memberships from continuing to authorize access
-- through retained user_scope_assignments rows and an otherwise valid auth session.

CREATE OR REPLACE FUNCTION private.has_user_permission(
  _company_id uuid,
  _scope_type text,
  _scope_id uuid,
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
      OR EXISTS (
        SELECT 1
        FROM public.user_scope_assignments a
        WHERE a.company_id = _company_id
          AND a.user_id = (SELECT auth.uid())
          AND a.scope_type = _scope_type
          AND a.scope_id = _scope_id
          AND CASE _permission
            WHEN 'view' THEN a.can_view
            WHEN 'create' THEN a.can_create
            WHEN 'edit' THEN a.can_edit
            WHEN 'delete' THEN a.can_delete
            WHEN 'approve' THEN a.can_approve
            WHEN 'issue' THEN a.can_issue
            WHEN 'receive' THEN a.can_receive
            WHEN 'transfer' THEN a.can_transfer
            WHEN 'inventory' THEN a.can_inventory
            ELSE false
          END
      )
    );
$function$;

CREATE OR REPLACE FUNCTION private.has_any_scope_permission(
  _company_id uuid,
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
      OR EXISTS (
        SELECT 1
        FROM public.user_scope_assignments a
        WHERE a.company_id = _company_id
          AND a.user_id = (SELECT auth.uid())
          AND CASE _permission
            WHEN 'view' THEN a.can_view
            WHEN 'create' THEN a.can_create
            WHEN 'edit' THEN a.can_edit
            WHEN 'delete' THEN a.can_delete
            WHEN 'approve' THEN a.can_approve
            WHEN 'issue' THEN a.can_issue
            WHEN 'receive' THEN a.can_receive
            WHEN 'transfer' THEN a.can_transfer
            WHEN 'inventory' THEN a.can_inventory
            ELSE false
          END
      )
    );
$function$;

CREATE OR REPLACE FUNCTION private.has_scope_assignment(
  _company_id uuid,
  _permission text,
  _management_id uuid,
  _site_id uuid,
  _service_id uuid,
  _department_id uuid,
  _unit_id uuid,
  _equipment_id uuid,
  _warehouse_id uuid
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
      OR EXISTS (
        SELECT 1
        FROM public.user_scope_assignments a
        WHERE a.company_id = _company_id
          AND a.user_id = (SELECT auth.uid())
          AND CASE _permission
            WHEN 'view' THEN a.can_view
            WHEN 'create' THEN a.can_create
            WHEN 'edit' THEN a.can_edit
            WHEN 'delete' THEN a.can_delete
            WHEN 'approve' THEN a.can_approve
            WHEN 'issue' THEN a.can_issue
            WHEN 'receive' THEN a.can_receive
            WHEN 'transfer' THEN a.can_transfer
            WHEN 'inventory' THEN a.can_inventory
            ELSE false
          END
          AND (
            (a.scope_type = 'management' AND a.scope_id = _management_id)
            OR (a.scope_type = 'site' AND a.scope_id = _site_id)
            OR (a.scope_type = 'service' AND a.scope_id = _service_id)
            OR (a.scope_type = 'department' AND a.scope_id = _department_id)
            OR (a.scope_type = 'unit' AND a.scope_id = _unit_id)
            OR (a.scope_type = 'equipment' AND a.scope_id = _equipment_id)
            OR (a.scope_type = 'warehouse' AND a.scope_id = _warehouse_id)
          )
      )
    );
$function$;
