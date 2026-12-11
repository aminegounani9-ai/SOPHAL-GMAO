-- All data was copied or intentionally reset before this migration.
-- Private backup snapshots named sophal_gmao_v2_pre_iam_20261211_* remain retained.
-- The following old structures are no longer referenced by active frontend or backend code.

drop table if exists public.user_scope_assignments cascade;
drop table if exists public.user_module_permissions cascade;
drop table if exists public.user_role_assignments cascade;
drop table if exists public.user_role_catalog cascade;

drop table if exists public.effectif_user_links cascade;
drop table if exists public.effectif_unites cascade;
drop table if exists public.effectif cascade;

drop table if exists public.warehouse_user_access cascade;

drop table if exists public.org_units cascade;
drop table if exists public.org_services cascade;
drop table if exists public.org_departments cascade;
drop table if exists public.org_sites cascade;
drop table if exists public.org_managements cascade;
