-- Merge equivalent permissive INSERT policies while preserving their OR semantics.
DROP POLICY IF EXISTS projects_insert_company_admin ON public.projects;
DROP POLICY IF EXISTS projects_insert_manager ON public.projects;

CREATE POLICY projects_insert_authorized_scope
ON public.projects
FOR INSERT
TO authenticated
WITH CHECK (
  created_by = (SELECT auth.uid())
  AND (
    private.has_company_access(company_id, ARRAY['owner','admin']::text[])
    OR private.can_access_project_scope(company_id,site_id,service_id,department_id,unit_id,equipment_id,'create')
    OR private.can_access_project_management(company_id,management_id,'create')
  )
);
