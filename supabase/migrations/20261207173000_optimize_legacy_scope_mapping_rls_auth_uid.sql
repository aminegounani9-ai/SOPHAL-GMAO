-- Performance-only RLS optimization.
-- Preserve the existing authorization predicates; evaluate auth.uid() once per statement.
DROP POLICY IF EXISTS engineering_legacy_scope_mappings_admin_insert
  ON public.engineering_legacy_scope_mappings;

CREATE POLICY engineering_legacy_scope_mappings_admin_insert
  ON public.engineering_legacy_scope_mappings
  FOR INSERT
  TO public
  WITH CHECK (
    private.has_company_access(company_id, ARRAY['owner', 'admin']::text[])
    AND created_by = (SELECT auth.uid())
    AND (
      (scope_type = 'management' AND EXISTS (
        SELECT 1 FROM public.org_managements x
        WHERE x.company_id = engineering_legacy_scope_mappings.company_id
          AND x.id = engineering_legacy_scope_mappings.scope_id
      ))
      OR (scope_type = 'site' AND EXISTS (
        SELECT 1 FROM public.org_sites x
        WHERE x.company_id = engineering_legacy_scope_mappings.company_id
          AND x.id = engineering_legacy_scope_mappings.scope_id
      ))
      OR (scope_type = 'service' AND EXISTS (
        SELECT 1 FROM public.org_services x
        WHERE x.company_id = engineering_legacy_scope_mappings.company_id
          AND x.id = engineering_legacy_scope_mappings.scope_id
      ))
      OR (scope_type = 'department' AND EXISTS (
        SELECT 1 FROM public.org_departments x
        WHERE x.company_id = engineering_legacy_scope_mappings.company_id
          AND x.id = engineering_legacy_scope_mappings.scope_id
      ))
      OR (scope_type = 'unit' AND EXISTS (
        SELECT 1 FROM public.org_units x
        WHERE x.company_id = engineering_legacy_scope_mappings.company_id
          AND x.id = engineering_legacy_scope_mappings.scope_id
      ))
    )
  );

DROP POLICY IF EXISTS engineering_legacy_scope_mappings_admin_update
  ON public.engineering_legacy_scope_mappings;

CREATE POLICY engineering_legacy_scope_mappings_admin_update
  ON public.engineering_legacy_scope_mappings
  FOR UPDATE
  TO public
  USING (
    private.has_company_access(company_id, ARRAY['owner', 'admin']::text[])
  )
  WITH CHECK (
    private.has_company_access(company_id, ARRAY['owner', 'admin']::text[])
    AND updated_by = (SELECT auth.uid())
    AND (
      (scope_type = 'management' AND EXISTS (
        SELECT 1 FROM public.org_managements x
        WHERE x.company_id = engineering_legacy_scope_mappings.company_id
          AND x.id = engineering_legacy_scope_mappings.scope_id
      ))
      OR (scope_type = 'site' AND EXISTS (
        SELECT 1 FROM public.org_sites x
        WHERE x.company_id = engineering_legacy_scope_mappings.company_id
          AND x.id = engineering_legacy_scope_mappings.scope_id
      ))
      OR (scope_type = 'service' AND EXISTS (
        SELECT 1 FROM public.org_services x
        WHERE x.company_id = engineering_legacy_scope_mappings.company_id
          AND x.id = engineering_legacy_scope_mappings.scope_id
      ))
      OR (scope_type = 'department' AND EXISTS (
        SELECT 1 FROM public.org_departments x
        WHERE x.company_id = engineering_legacy_scope_mappings.company_id
          AND x.id = engineering_legacy_scope_mappings.scope_id
      ))
      OR (scope_type = 'unit' AND EXISTS (
        SELECT 1 FROM public.org_units x
        WHERE x.company_id = engineering_legacy_scope_mappings.company_id
          AND x.id = engineering_legacy_scope_mappings.scope_id
      ))
    )
  );
