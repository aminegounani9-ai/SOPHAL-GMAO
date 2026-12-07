-- Enforce a single canonical equipment identity on PM write paths.
-- Historical rows with equipment_id IS NULL remain readable/editable by their machine_tag scope.
DROP POLICY IF EXISTS pm_programmees_insert_planner ON public.pm_programmees;
CREATE POLICY pm_programmees_insert_planner
ON public.pm_programmees
FOR INSERT TO authenticated
WITH CHECK (
  private.has_module_permission(company_id, ARRAY['engPm']::text[], 'create')
  AND NULLIF(btrim(machine_tag), '') IS NOT NULL
  AND private.can_access_equipment_tag(company_id, machine_tag, 'create')
  AND (
    equipment_id IS NULL
    OR EXISTS (
      SELECT 1 FROM public.org_equipment e
      WHERE e.company_id = pm_programmees.company_id
        AND e.id = pm_programmees.equipment_id
        AND e.equipment_tag = pm_programmees.machine_tag
    )
  )
);

DROP POLICY IF EXISTS pm_programmees_update_planner ON public.pm_programmees;
CREATE POLICY pm_programmees_update_planner
ON public.pm_programmees
FOR UPDATE TO authenticated
USING (
  private.has_module_permission(company_id, ARRAY['engPm']::text[], 'edit')
  AND private.can_access_equipment_tag(company_id, machine_tag, 'edit')
  AND (
    equipment_id IS NULL
    OR EXISTS (
      SELECT 1 FROM public.org_equipment e
      WHERE e.company_id = pm_programmees.company_id
        AND e.id = pm_programmees.equipment_id
        AND e.equipment_tag = pm_programmees.machine_tag
    )
  )
)
WITH CHECK (
  private.has_module_permission(company_id, ARRAY['engPm']::text[], 'edit')
  AND private.can_access_equipment_tag(company_id, machine_tag, 'edit')
  AND (
    equipment_id IS NULL
    OR EXISTS (
      SELECT 1 FROM public.org_equipment e
      WHERE e.company_id = pm_programmees.company_id
        AND e.id = pm_programmees.equipment_id
        AND e.equipment_tag = pm_programmees.machine_tag
    )
  )
);

DROP POLICY IF EXISTS pm_programmees_delete_manager ON public.pm_programmees;
CREATE POLICY pm_programmees_delete_manager
ON public.pm_programmees
FOR DELETE TO authenticated
USING (
  private.has_module_permission(company_id, ARRAY['engPm']::text[], 'delete')
  AND private.can_access_equipment_tag(company_id, machine_tag, 'delete')
  AND (
    equipment_id IS NULL
    OR EXISTS (
      SELECT 1 FROM public.org_equipment e
      WHERE e.company_id = pm_programmees.company_id
        AND e.id = pm_programmees.equipment_id
        AND e.equipment_tag = pm_programmees.machine_tag
    )
  )
);

DROP POLICY IF EXISTS pm_realisees_update_scoped ON public.pm_realisees;
CREATE POLICY pm_realisees_update_scoped
ON public.pm_realisees
FOR UPDATE TO authenticated
USING (
  private.has_module_permission(company_id, ARRAY['engPm']::text[], 'edit')
  AND private.can_access_equipment_tag(company_id, machine_tag, 'edit')
  AND EXISTS (
    SELECT 1 FROM public.pm_programmees p
    WHERE p.company_id = pm_realisees.company_id
      AND p.id = pm_realisees.id_pm_prog
      AND p.equipment_id IS NOT DISTINCT FROM pm_realisees.equipment_id
      AND p.machine_tag = pm_realisees.machine_tag
  )
)
WITH CHECK (
  private.has_module_permission(company_id, ARRAY['engPm']::text[], 'edit')
  AND private.can_access_equipment_tag(company_id, machine_tag, 'edit')
  AND EXISTS (
    SELECT 1 FROM public.pm_programmees p
    WHERE p.company_id = pm_realisees.company_id
      AND p.id = pm_realisees.id_pm_prog
      AND p.equipment_id IS NOT DISTINCT FROM pm_realisees.equipment_id
      AND p.machine_tag = pm_realisees.machine_tag
  )
);

DROP POLICY IF EXISTS pm_realisees_delete_scoped ON public.pm_realisees;
CREATE POLICY pm_realisees_delete_scoped
ON public.pm_realisees
FOR DELETE TO authenticated
USING (
  private.has_module_permission(company_id, ARRAY['engPm']::text[], 'delete')
  AND private.can_access_equipment_tag(company_id, machine_tag, 'delete')
  AND EXISTS (
    SELECT 1 FROM public.pm_programmees p
    WHERE p.company_id = pm_realisees.company_id
      AND p.id = pm_realisees.id_pm_prog
      AND p.equipment_id IS NOT DISTINCT FROM pm_realisees.equipment_id
      AND p.machine_tag = pm_realisees.machine_tag
  )
);
