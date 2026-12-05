-- Remove TRUNCATE from browser-facing roles on all current public tables.
-- Row-level security does not constrain TRUNCATE.
REVOKE TRUNCATE ON ALL TABLES IN SCHEMA public FROM anon, authenticated;

-- Prevent future tables created by postgres from inheriting this privilege.
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
REVOKE TRUNCATE ON TABLES FROM anon, authenticated;

-- NOTE: the current migration executor is postgres but is not a member of
-- supabase_admin and cannot alter that role's default privileges. The existing
-- supabase_admin default ACL still grants TRUNCATE to anon/authenticated for
-- tables it creates. This limitation is documented in SECURITY_AUDIT.md and
-- must be resolved by an authorized supabase_admin session.
