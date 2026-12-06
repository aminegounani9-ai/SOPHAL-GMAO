-- Remove duplicate SELECT policies whose predicates are exactly covered by
-- the existing ALL policies. The ALL policies retain the same SELECT access.
DROP POLICY IF EXISTS effectif_unites_read_management ON public.effectif_unites;
DROP POLICY IF EXISTS engineering_stock_access_admin_read ON public.engineering_stock_access;
