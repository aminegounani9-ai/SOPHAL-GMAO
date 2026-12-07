
DROP POLICY IF EXISTS pm_programmees_read_scoped ON public.pm_programmees;
CREATE POLICY pm_programmees_read_scoped ON public.pm_programmees
FOR SELECT TO authenticated
USING (
  private.has_module_permission(company_id,ARRAY['engPm','engDashboard','engStats'],'view')
  AND (
    (equipment_id IS NOT NULL AND private.can_view_org_equipment(company_id,equipment_id))
    OR (equipment_id IS NULL AND NULLIF(BTRIM(machine_tag),'') IS NOT NULL
        AND private.can_access_equipment_tag(company_id,machine_tag,'view'))
    OR (
      equipment_id IS NULL
      AND NULLIF(BTRIM(machine_tag),'') IS NOT NULL
      AND NOT EXISTS (SELECT 1 FROM public.org_equipment e
        WHERE e.company_id=pm_programmees.company_id AND e.equipment_tag=pm_programmees.machine_tag)
      AND EXISTS (SELECT 1 FROM public.org_units u
        WHERE u.company_id=pm_programmees.company_id
          AND (
            upper(regexp_replace(coalesce(u.code,''),'[^A-Z0-9]','','g'))=upper(regexp_replace(pm_programmees.unite,'[^A-Z0-9]','','g'))
            OR upper(regexp_replace(coalesce(u.name,''),'[^A-Z0-9]','','g'))=upper(regexp_replace(pm_programmees.unite,'[^A-Z0-9]','','g'))
          )
          AND private.can_view_org_unit(u.company_id,u.id))
    )
  )
);

DROP POLICY IF EXISTS pm_realisees_read_scoped ON public.pm_realisees;
CREATE POLICY pm_realisees_read_scoped ON public.pm_realisees
FOR SELECT TO authenticated
USING (
  private.has_module_permission(company_id,ARRAY['engPm','engDashboard','engStats'],'view')
  AND (
    (equipment_id IS NOT NULL AND private.can_view_org_equipment(company_id,equipment_id))
    OR (equipment_id IS NULL AND NULLIF(BTRIM(machine_tag),'') IS NOT NULL
        AND private.can_access_equipment_tag(company_id,machine_tag,'view'))
    OR (
      equipment_id IS NULL
      AND NULLIF(BTRIM(machine_tag),'') IS NOT NULL
      AND NOT EXISTS (SELECT 1 FROM public.org_equipment e
        WHERE e.company_id=pm_realisees.company_id AND e.equipment_tag=pm_realisees.machine_tag)
      AND EXISTS (SELECT 1 FROM public.org_units u
        WHERE u.company_id=pm_realisees.company_id
          AND (
            upper(regexp_replace(coalesce(u.code,''),'[^A-Z0-9]','','g'))=upper(regexp_replace(pm_realisees.unite,'[^A-Z0-9]','','g'))
            OR upper(regexp_replace(coalesce(u.name,''),'[^A-Z0-9]','','g'))=upper(regexp_replace(pm_realisees.unite,'[^A-Z0-9]','','g'))
          )
          AND private.can_view_org_unit(u.company_id,u.id))
    )
  )
);
NOTIFY pgrst,'reload schema';

