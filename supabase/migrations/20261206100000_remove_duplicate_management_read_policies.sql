-- Remove duplicate SELECT policies whose predicates are already covered
-- exactly by the existing ALL policies. Effective permissions are unchanged.
DROP POLICY IF EXISTS effectif_unites_read_management ON public.effectif_unites;
DROP POLICY IF EXISTS engineering_stock_access_admin_read ON public.engineering_stock_access;
