-- Delegate competence and qualification records to the existing Engineering Personnel module.
-- Owner/Admin access remains available through private.has_module_permission().
DROP POLICY IF EXISTS employee_competency_catalog_admin_all ON public.employee_competency_catalog;
DROP POLICY IF EXISTS employee_competency_catalog_read ON public.employee_competency_catalog;
DROP POLICY IF EXISTS employee_competency_catalog_insert ON public.employee_competency_catalog;
DROP POLICY IF EXISTS employee_competency_catalog_update ON public.employee_competency_catalog;
DROP POLICY IF EXISTS employee_competency_catalog_delete ON public.employee_competency_catalog;
CREATE POLICY employee_competency_catalog_read ON public.employee_competency_catalog FOR SELECT TO authenticated USING (private.has_module_permission(company_id, ARRAY['engPeople'::text], 'view'::text));
CREATE POLICY employee_competency_catalog_insert ON public.employee_competency_catalog FOR INSERT TO authenticated WITH CHECK (private.has_module_permission(company_id, ARRAY['engPeople'::text], 'create'::text));
CREATE POLICY employee_competency_catalog_update ON public.employee_competency_catalog FOR UPDATE TO authenticated USING (private.has_module_permission(company_id, ARRAY['engPeople'::text], 'edit'::text)) WITH CHECK (private.has_module_permission(company_id, ARRAY['engPeople'::text], 'edit'::text));
CREATE POLICY employee_competency_catalog_delete ON public.employee_competency_catalog FOR DELETE TO authenticated USING (private.has_module_permission(company_id, ARRAY['engPeople'::text], 'delete'::text));

DROP POLICY IF EXISTS effectif_competency_assessments_admin_all ON public.effectif_competency_assessments;
DROP POLICY IF EXISTS effectif_competency_assessments_read ON public.effectif_competency_assessments;
DROP POLICY IF EXISTS effectif_competency_assessments_insert ON public.effectif_competency_assessments;
DROP POLICY IF EXISTS effectif_competency_assessments_update ON public.effectif_competency_assessments;
DROP POLICY IF EXISTS effectif_competency_assessments_delete ON public.effectif_competency_assessments;
CREATE POLICY effectif_competency_assessments_read ON public.effectif_competency_assessments FOR SELECT TO authenticated USING (private.has_module_permission(company_id, ARRAY['engPeople'::text], 'view'::text));
CREATE POLICY effectif_competency_assessments_insert ON public.effectif_competency_assessments FOR INSERT TO authenticated WITH CHECK (private.has_module_permission(company_id, ARRAY['engPeople'::text], 'create'::text));
CREATE POLICY effectif_competency_assessments_update ON public.effectif_competency_assessments FOR UPDATE TO authenticated USING (private.has_module_permission(company_id, ARRAY['engPeople'::text], 'edit'::text)) WITH CHECK (private.has_module_permission(company_id, ARRAY['engPeople'::text], 'edit'::text));
CREATE POLICY effectif_competency_assessments_delete ON public.effectif_competency_assessments FOR DELETE TO authenticated USING (private.has_module_permission(company_id, ARRAY['engPeople'::text], 'delete'::text));

DROP POLICY IF EXISTS effectif_development_records_admin_all ON public.effectif_development_records;
DROP POLICY IF EXISTS effectif_development_records_read ON public.effectif_development_records;
DROP POLICY IF EXISTS effectif_development_records_insert ON public.effectif_development_records;
DROP POLICY IF EXISTS effectif_development_records_update ON public.effectif_development_records;
DROP POLICY IF EXISTS effectif_development_records_delete ON public.effectif_development_records;
CREATE POLICY effectif_development_records_read ON public.effectif_development_records FOR SELECT TO authenticated USING (private.has_module_permission(company_id, ARRAY['engPeople'::text], 'view'::text));
CREATE POLICY effectif_development_records_insert ON public.effectif_development_records FOR INSERT TO authenticated WITH CHECK (private.has_module_permission(company_id, ARRAY['engPeople'::text], 'create'::text));
CREATE POLICY effectif_development_records_update ON public.effectif_development_records FOR UPDATE TO authenticated USING (private.has_module_permission(company_id, ARRAY['engPeople'::text], 'edit'::text)) WITH CHECK (private.has_module_permission(company_id, ARRAY['engPeople'::text], 'edit'::text));
CREATE POLICY effectif_development_records_delete ON public.effectif_development_records FOR DELETE TO authenticated USING (private.has_module_permission(company_id, ARRAY['engPeople'::text], 'delete'::text));