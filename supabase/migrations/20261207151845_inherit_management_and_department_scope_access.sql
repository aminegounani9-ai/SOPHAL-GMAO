CREATE OR REPLACE FUNCTION private.can_view_org_site(_company_id uuid, _site_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $function$
  SELECT private.has_company_access(_company_id, ARRAY['owner','admin'])
    OR private.has_user_permission(_company_id,'site',_site_id,'view')
    OR EXISTS (
      SELECT 1 FROM public.org_sites s
      WHERE s.company_id=_company_id AND s.id=_site_id
        AND private.has_user_permission(_company_id,'management',s.management_id,'view')
    )
    OR EXISTS (
      SELECT 1 FROM public.org_services s
      WHERE s.company_id=_company_id AND s.site_id=_site_id
        AND private.has_user_permission(_company_id,'service',s.id,'view')
    )
    OR EXISTS (
      SELECT 1 FROM public.org_departments d
      JOIN public.org_services s ON s.company_id=d.company_id AND s.id=d.service_id
      WHERE d.company_id=_company_id AND s.site_id=_site_id
        AND private.has_user_permission(_company_id,'department',d.id,'view')
    )
    OR EXISTS (
      SELECT 1 FROM public.org_units u
      WHERE u.company_id=_company_id AND u.site_id=_site_id
        AND private.has_user_permission(_company_id,'unit',u.id,'view')
    )
    OR EXISTS (
      SELECT 1 FROM public.org_equipment e
      WHERE e.company_id=_company_id AND e.site_id=_site_id
        AND private.has_user_permission(_company_id,'equipment',e.id,'view')
    )
    OR EXISTS (
      SELECT 1 FROM public.warehouses w
      WHERE w.company_id=_company_id AND w.site_id=_site_id
        AND private.has_user_permission(_company_id,'warehouse',w.id,'view')
    );
$function$;

CREATE OR REPLACE FUNCTION private.can_view_org_service(_company_id uuid, _service_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $function$
  SELECT private.has_company_access(_company_id, ARRAY['owner','admin'])
    OR private.has_user_permission(_company_id,'service',_service_id,'view')
    OR EXISTS (
      SELECT 1 FROM public.org_services sv
      LEFT JOIN public.org_sites st ON st.company_id=sv.company_id AND st.id=sv.site_id
      WHERE sv.company_id=_company_id AND sv.id=_service_id
        AND private.has_user_permission(_company_id,'management',coalesce(sv.management_id,st.management_id),'view')
    )
    OR EXISTS (
      SELECT 1 FROM public.org_services sv
      WHERE sv.company_id=_company_id AND sv.id=_service_id
        AND private.has_user_permission(_company_id,'site',sv.site_id,'view')
    )
    OR EXISTS (
      SELECT 1 FROM public.org_departments d
      WHERE d.company_id=_company_id AND d.service_id=_service_id
        AND private.has_user_permission(_company_id,'department',d.id,'view')
    )
    OR EXISTS (
      SELECT 1 FROM public.org_units u
      WHERE u.company_id=_company_id AND u.service_id=_service_id
        AND private.has_user_permission(_company_id,'unit',u.id,'view')
    )
    OR EXISTS (
      SELECT 1 FROM public.org_equipment e
      WHERE e.company_id=_company_id AND e.service_id=_service_id
        AND private.has_user_permission(_company_id,'equipment',e.id,'view')
    )
    OR EXISTS (
      SELECT 1 FROM public.warehouses w
      WHERE w.company_id=_company_id AND w.service_id=_service_id
        AND private.has_user_permission(_company_id,'warehouse',w.id,'view')
    );
$function$;

CREATE OR REPLACE FUNCTION private.can_view_org_department(_company_id uuid, _department_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $function$
  SELECT private.has_company_access(_company_id, ARRAY['owner','admin'])
    OR EXISTS (
      SELECT 1
      FROM public.org_departments d
      LEFT JOIN public.org_services sv ON sv.company_id=d.company_id AND sv.id=d.service_id
      LEFT JOIN public.org_sites st ON st.company_id=d.company_id AND st.id=coalesce(d.site_id,sv.site_id)
      WHERE d.company_id=_company_id AND d.id=_department_id
        AND private.has_scope_assignment(
          _company_id,'view',coalesce(sv.management_id,st.management_id),
          coalesce(d.site_id,sv.site_id),d.service_id,d.id,NULL,NULL,NULL
        )
    )
    OR EXISTS (
      SELECT 1 FROM public.org_units u
      WHERE u.company_id=_company_id AND u.department_id=_department_id
        AND private.has_user_permission(_company_id,'unit',u.id,'view')
    )
    OR EXISTS (
      SELECT 1 FROM public.org_equipment e
      WHERE e.company_id=_company_id AND e.department_id=_department_id
        AND private.can_view_org_equipment(_company_id,e.id)
    )
    OR EXISTS (
      SELECT 1 FROM public.warehouses w
      WHERE w.company_id=_company_id AND w.department_id=_department_id
        AND private.can_access_warehouse(_company_id,w.id,'view')
    );
$function$;

CREATE OR REPLACE FUNCTION private.can_access_warehouse(_company_id uuid, _warehouse_id uuid, _permission text DEFAULT 'view')
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $function$
  SELECT private.has_company_access(_company_id,ARRAY['owner','admin'])
    OR EXISTS (
      SELECT 1
      FROM public.warehouse_user_access a
      JOIN public.company_members cm
        ON cm.company_id=a.company_id AND cm.user_id=a.user_id AND cm.is_active
      WHERE a.company_id=_company_id AND a.warehouse_id=_warehouse_id
        AND a.user_id=(SELECT auth.uid())
        AND (
          (_permission='view' AND a.can_view)
          OR (_permission='issue' AND a.can_issue AND cm.role='warehouse')
        )
    )
    OR EXISTS (
      SELECT 1
      FROM public.warehouses w
      LEFT JOIN public.org_equipment e
        ON e.company_id=w.company_id AND e.id=w.equipment_id
      LEFT JOIN public.org_units u
        ON u.company_id=w.company_id AND u.id=coalesce(w.unit_id,e.unit_id)
      LEFT JOIN public.org_departments d
        ON d.company_id=w.company_id AND d.id=coalesce(w.department_id,e.department_id,u.department_id)
      LEFT JOIN public.org_services sv
        ON sv.company_id=w.company_id AND sv.id=coalesce(w.service_id,e.service_id,u.service_id,d.service_id)
      LEFT JOIN public.org_sites st
        ON st.company_id=w.company_id AND st.id=coalesce(w.site_id,e.site_id,u.site_id,d.site_id,sv.site_id)
      WHERE w.company_id=_company_id AND w.id=_warehouse_id
        AND private.has_scope_assignment(
          _company_id,_permission,st.management_id,
          coalesce(w.site_id,e.site_id,u.site_id,d.site_id,sv.site_id),
          coalesce(w.service_id,e.service_id,u.service_id,d.service_id),
          coalesce(w.department_id,e.department_id,u.department_id,d.id),
          coalesce(w.unit_id,e.unit_id,u.id),
          coalesce(w.equipment_id,e.id),w.id
        )
    );
$function$;

ALTER POLICY org_managements_member_read ON public.org_managements
  USING (
    (
      private.has_module_permission(company_id, ARRAY[
        'organization','equipment','spareParts','requests','projects','stock','warehouses',
        'inventory','transfers','locations','engPeople'
      ], 'view')
      AND (
        private.has_company_access(company_id, ARRAY['owner','admin'])
        OR private.has_user_permission(company_id,'management',id,'view')
        OR EXISTS (
          SELECT 1 FROM public.org_sites s
          WHERE s.company_id=org_managements.company_id
            AND s.management_id=org_managements.id
            AND private.can_view_org_site(s.company_id,s.id)
        )
      )
    )
    OR private.can_access_project_management(company_id,id,'view')
    OR private.can_access_project_management(company_id,id,'create')
  );
