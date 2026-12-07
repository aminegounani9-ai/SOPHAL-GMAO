
CREATE OR REPLACE FUNCTION private.can_access_engineering_unit_label(
  _company_id uuid, _unit_label text, _permission text DEFAULT 'view'
) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO ''
AS $function$
  SELECT EXISTS (
    SELECT 1
    FROM public.org_units u
    LEFT JOIN public.org_sites st ON st.company_id=u.company_id AND st.id=u.site_id
    WHERE u.company_id=_company_id
      AND (
        upper(regexp_replace(coalesce(u.code,''),'[^A-Z0-9]','','g'))=upper(regexp_replace(coalesce(_unit_label,''),'[^A-Z0-9]','','g'))
        OR upper(regexp_replace(coalesce(u.name,''),'[^A-Z0-9]','','g'))=upper(regexp_replace(coalesce(_unit_label,''),'[^A-Z0-9]','','g'))
      )
      AND private.has_scope_assignment(
        u.company_id,_permission,st.management_id,u.site_id,u.service_id,u.department_id,u.id,NULL,NULL
      )
  );
$function$;

DROP POLICY IF EXISTS sop_read_scoped ON public.sop;
CREATE POLICY sop_read_scoped ON public.sop
FOR SELECT TO authenticated
USING (
  private.has_module_permission(company_id,ARRAY['engSop','engSettings','engPm'],'view')
  AND (
    (
      NULLIF(BTRIM(machine),'') IS NOT NULL
      AND private.can_access_equipment_tag(company_id,machine,'view')
      AND (NULLIF(BTRIM(unite),'') IS NULL OR private.can_access_engineering_unit_label(company_id,unite,'view'))
    )
    OR (
      NULLIF(BTRIM(machine),'') IS NULL
      AND NULLIF(BTRIM(unite),'') IS NOT NULL
      AND private.can_access_engineering_unit_label(company_id,unite,'view')
    )
    OR (
      NULLIF(BTRIM(machine),'') IS NULL AND NULLIF(BTRIM(unite),'') IS NULL
      AND private.has_any_scope_permission(company_id,'view')
    )
  )
);

DROP POLICY IF EXISTS sop_insert_scoped ON public.sop;
CREATE POLICY sop_insert_scoped ON public.sop
FOR INSERT TO authenticated
WITH CHECK (
  private.has_module_permission(company_id,ARRAY['engSop'],'create')
  AND (
    (
      NULLIF(BTRIM(machine),'') IS NOT NULL
      AND private.can_access_equipment_tag(company_id,machine,'create')
      AND (NULLIF(BTRIM(unite),'') IS NULL OR private.can_access_engineering_unit_label(company_id,unite,'create'))
    )
    OR (
      NULLIF(BTRIM(machine),'') IS NULL
      AND NULLIF(BTRIM(unite),'') IS NOT NULL
      AND private.can_access_engineering_unit_label(company_id,unite,'create')
    )
    OR (
      NULLIF(BTRIM(machine),'') IS NULL AND NULLIF(BTRIM(unite),'') IS NULL
      AND private.has_any_scope_permission(company_id,'create')
    )
  )
);

DROP POLICY IF EXISTS sop_update_scoped ON public.sop;
CREATE POLICY sop_update_scoped ON public.sop
FOR UPDATE TO authenticated
USING (
  private.has_module_permission(company_id,ARRAY['engSop'],'edit')
  AND (
    (
      NULLIF(BTRIM(machine),'') IS NOT NULL
      AND private.can_access_equipment_tag(company_id,machine,'edit')
      AND (NULLIF(BTRIM(unite),'') IS NULL OR private.can_access_engineering_unit_label(company_id,unite,'edit'))
    )
    OR (
      NULLIF(BTRIM(machine),'') IS NULL
      AND NULLIF(BTRIM(unite),'') IS NOT NULL
      AND private.can_access_engineering_unit_label(company_id,unite,'edit')
    )
    OR (
      NULLIF(BTRIM(machine),'') IS NULL AND NULLIF(BTRIM(unite),'') IS NULL
      AND private.has_any_scope_permission(company_id,'edit')
    )
  )
)
WITH CHECK (
  private.has_module_permission(company_id,ARRAY['engSop'],'edit')
  AND (
    (
      NULLIF(BTRIM(machine),'') IS NOT NULL
      AND private.can_access_equipment_tag(company_id,machine,'edit')
      AND (NULLIF(BTRIM(unite),'') IS NULL OR private.can_access_engineering_unit_label(company_id,unite,'edit'))
    )
    OR (
      NULLIF(BTRIM(machine),'') IS NULL
      AND NULLIF(BTRIM(unite),'') IS NOT NULL
      AND private.can_access_engineering_unit_label(company_id,unite,'edit')
    )
    OR (
      NULLIF(BTRIM(machine),'') IS NULL AND NULLIF(BTRIM(unite),'') IS NULL
      AND private.has_any_scope_permission(company_id,'edit')
    )
  )
);

DROP POLICY IF EXISTS sop_delete_scoped ON public.sop;
CREATE POLICY sop_delete_scoped ON public.sop
FOR DELETE TO authenticated
USING (
  private.has_module_permission(company_id,ARRAY['engSop'],'delete')
  AND (
    (
      NULLIF(BTRIM(machine),'') IS NOT NULL
      AND private.can_access_equipment_tag(company_id,machine,'delete')
      AND (NULLIF(BTRIM(unite),'') IS NULL OR private.can_access_engineering_unit_label(company_id,unite,'delete'))
    )
    OR (
      NULLIF(BTRIM(machine),'') IS NULL
      AND NULLIF(BTRIM(unite),'') IS NOT NULL
      AND private.can_access_engineering_unit_label(company_id,unite,'delete')
    )
    OR (
      NULLIF(BTRIM(machine),'') IS NULL AND NULLIF(BTRIM(unite),'') IS NULL
      AND private.has_any_scope_permission(company_id,'delete')
    )
  )
);
NOTIFY pgrst,'reload schema';

