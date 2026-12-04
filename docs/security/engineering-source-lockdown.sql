-- SOPHAL GMAO — legacy Engineering source project security remediation
-- Target ONLY: Supabase project ceetfduiikmnbahpmxbp (Engineering source).
-- Do NOT apply this file to the unified SOPHAL-GMAO project hjuidamnavreywfguhww.
-- Applied on 2026-12-04 via Supabase migrations:
--   20261204214429_engineering_legacy_security_lockdown
--   202612042147xx_engineering_legacy_view_function_hardening
--
-- Purpose:
-- 1) Remove all anon/public RLS policies from public schema.
-- 2) Remove anon table/sequence grants and public RPC execution.
-- 3) Keep RLS enabled and preserve all existing records/tables.
-- 4) Make aggregate views security_invoker and pin sensitive function search_path.
--
-- First migration:
DO $$
DECLARE p record;
BEGIN
  FOR p IN
    SELECT schemaname, tablename, policyname
    FROM pg_policies
    WHERE schemaname = 'public'
      AND ('anon' = ANY(roles) OR 'public' = ANY(roles))
  LOOP
    EXECUTE format('DROP POLICY %I ON %I.%I', p.policyname, p.schemaname, p.tablename);
  END LOOP;
END $$;

REVOKE ALL PRIVILEGES ON ALL TABLES IN SCHEMA public FROM anon;
REVOKE ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA public FROM anon;
REVOKE EXECUTE ON ALL FUNCTIONS IN SCHEMA public FROM PUBLIC, anon, authenticated;

ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE ALL ON TABLES FROM anon;
ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE ALL ON SEQUENCES FROM anon;
ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE EXECUTE ON FUNCTIONS FROM PUBLIC, anon, authenticated;

-- Second migration:
ALTER VIEW public.v_pannes_par_mois SET (security_invoker = true);
ALTER VIEW public.v_top_machines SET (security_invoker = true);

ALTER FUNCTION public.login_engineering(text,text) SET search_path = pg_catalog;
ALTER FUNCTION public.login_technicien(text,text) SET search_path = pg_catalog, extensions;
ALTER FUNCTION public.creer_compte_technicien(text,text,text,text,text,text,text,text,text,text,integer,integer) SET search_path = pg_catalog, extensions;
ALTER FUNCTION public.set_updated_at() SET search_path = pg_catalog;
ALTER FUNCTION public.update_date_modification() SET search_path = pg_catalog;

-- Verification queries:
-- SELECT count(*) FROM pg_policies
-- WHERE schemaname='public' AND ('anon'=ANY(roles) OR 'public'=ANY(roles));
-- SELECT count(*) FROM information_schema.role_table_grants
-- WHERE table_schema='public' AND grantee='anon';
-- SELECT has_function_privilege('anon','public.login_engineering(text,text)','EXECUTE');
-- SELECT has_function_privilege('anon','public.creer_compte_technicien(text,text,text,text,text,text,text,text,text,text,integer,integer)','EXECUTE');
