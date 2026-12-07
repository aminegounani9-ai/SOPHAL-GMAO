
CREATE OR REPLACE FUNCTION private.can_access_spare_request(
  _company_id uuid, _request_id uuid, _permission text DEFAULT 'view'
) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO ''
AS $function$
  SELECT EXISTS (
    SELECT 1 FROM public.spare_part_requests r
    WHERE r.id=_request_id AND r.company_id=_company_id
      AND private.has_module_permission(_company_id,ARRAY['requests','spareParts','engRequests'],_permission)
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

-- Keep the existing, validated workflow logic; extend only its module-key contract
-- so Engineering Requests can create requests through the same Stock workflow.
DO $migration$
DECLARE v_definition text;
BEGIN
  SELECT pg_get_functiondef(
    'public.create_spare_part_issue_request(uuid,text,jsonb,text,text,text,text,text,date,text,uuid,uuid,uuid,uuid,uuid,uuid)'::regprocedure
  ) INTO v_definition;
  v_definition := replace(v_definition, 'array[''requests'',''spareParts'']', 'array[''requests'',''spareParts'',''engRequests'']');
  v_definition := replace(v_definition, 'mp.module_key in (''requests'',''spareParts'')', 'mp.module_key in (''requests'',''spareParts'',''engRequests'')');
  EXECUTE v_definition;

  SELECT pg_get_functiondef(
    'public.create_engineering_linked_spare_part_request(bigint,uuid,text,jsonb,text,text,text,date,text,uuid,uuid,uuid,uuid,uuid,uuid)'::regprocedure
  ) INTO v_definition;
  v_definition := replace(v_definition, 'array[''requests'',''spareParts'']', 'array[''requests'',''spareParts'',''engRequests'']');
  EXECUTE v_definition;
END;
$migration$;
NOTIFY pgrst,'reload schema';

