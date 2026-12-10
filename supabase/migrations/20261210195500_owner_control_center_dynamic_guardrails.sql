-- Replace the stale hard-coded Owner UUID with the active SOPHAL owner membership.
-- Protect every Owner membership/role at the database layer.
-- Restore the Owner Control Center read path without widening tenant access.

CREATE OR REPLACE FUNCTION private.is_sophal_platform_owner()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $function$
  SELECT private.has_company_access(
    '496c6d2b-df22-4859-af96-48196b0a39c3'::uuid,
    ARRAY['owner']::text[]
  );
$function$;

REVOKE ALL ON FUNCTION private.is_sophal_platform_owner() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.is_sophal_platform_owner() TO authenticated;

CREATE OR REPLACE FUNCTION private.protect_owner_membership()
RETURNS trigger
LANGUAGE plpgsql
SET search_path TO ''
AS $function$
BEGIN
  IF TG_OP = 'DELETE' THEN
    IF OLD.role = 'owner' THEN
      RAISE EXCEPTION 'Owner membership is protected; use a controlled ownership transfer.'
        USING ERRCODE = '42501';
    END IF;
    RETURN OLD;
  END IF;

  IF OLD.role = 'owner' AND (
    NEW.user_id IS DISTINCT FROM OLD.user_id
    OR NEW.company_id IS DISTINCT FROM OLD.company_id
    OR NEW.role IS DISTINCT FROM OLD.role
    OR NEW.is_active IS DISTINCT FROM OLD.is_active
    OR NEW.reports_to_user_id IS DISTINCT FROM OLD.reports_to_user_id
  ) THEN
    RAISE EXCEPTION 'Owner identity, role, active status and reporting line are protected.'
      USING ERRCODE = '42501';
  END IF;

  RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION private.protect_owner_membership() FROM PUBLIC, anon, authenticated;
DROP TRIGGER IF EXISTS protect_owner_membership ON public.company_members;
CREATE TRIGGER protect_owner_membership
BEFORE UPDATE OR DELETE ON public.company_members
FOR EACH ROW EXECUTE FUNCTION private.protect_owner_membership();

CREATE OR REPLACE FUNCTION private.protect_owner_role_assignment()
RETURNS trigger
LANGUAGE plpgsql
SET search_path TO ''
AS $function$
BEGIN
  IF TG_OP = 'DELETE' THEN
    IF OLD.role_key = 'owner' THEN
      RAISE EXCEPTION 'Owner role assignment is protected.'
        USING ERRCODE = '42501';
    END IF;
    RETURN OLD;
  END IF;

  IF OLD.role_key = 'owner' AND (
    NEW.company_id IS DISTINCT FROM OLD.company_id
    OR NEW.user_id IS DISTINCT FROM OLD.user_id
    OR NEW.role_key IS DISTINCT FROM OLD.role_key
    OR NEW.is_primary IS DISTINCT FROM OLD.is_primary
  ) THEN
    RAISE EXCEPTION 'Owner role assignment is protected.'
      USING ERRCODE = '42501';
  END IF;

  RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION private.protect_owner_role_assignment() FROM PUBLIC, anon, authenticated;
DROP TRIGGER IF EXISTS protect_owner_role_assignment ON public.user_role_assignments;
CREATE TRIGGER protect_owner_role_assignment
BEFORE UPDATE OR DELETE ON public.user_role_assignments
FOR EACH ROW EXECUTE FUNCTION private.protect_owner_role_assignment();

DROP POLICY IF EXISTS members_insert_owner_bootstrap_or_admin ON public.company_members;
CREATE POLICY members_insert_owner_bootstrap_or_admin
ON public.company_members
FOR INSERT TO authenticated
WITH CHECK (
  (
    user_id = (SELECT auth.uid())
    AND role = 'owner'
    AND EXISTS (
      SELECT 1
      FROM public.companies c
      WHERE c.id = company_members.company_id
        AND c.created_by = (SELECT auth.uid())
    )
  )
  OR (
    role <> 'owner'
    AND private.has_company_access(company_id, ARRAY['owner'::text, 'admin'::text])
  )
);

DROP POLICY IF EXISTS members_update_admin ON public.company_members;
CREATE POLICY members_update_admin
ON public.company_members
FOR UPDATE TO authenticated
USING (
  user_id <> (SELECT auth.uid())
  AND role <> 'owner'
  AND private.has_company_access(company_id, ARRAY['owner'::text, 'admin'::text])
)
WITH CHECK (
  user_id <> (SELECT auth.uid())
  AND role <> 'owner'
  AND private.has_company_access(company_id, ARRAY['owner'::text, 'admin'::text])
);

DROP POLICY IF EXISTS members_delete_admin ON public.company_members;
CREATE POLICY members_delete_admin
ON public.company_members
FOR DELETE TO authenticated
USING (
  user_id <> (SELECT auth.uid())
  AND role <> 'owner'
  AND private.has_company_access(company_id, ARRAY['owner'::text, 'admin'::text])
);

DROP POLICY IF EXISTS "platform errors owner read" ON public.platform_app_errors;
CREATE POLICY "platform errors owner read"
ON public.platform_app_errors
FOR SELECT TO authenticated
USING (private.is_sophal_platform_owner());

DROP POLICY IF EXISTS "platform errors owner delete" ON public.platform_app_errors;
CREATE POLICY "platform errors owner delete"
ON public.platform_app_errors
FOR DELETE TO authenticated
USING (private.is_sophal_platform_owner());

DROP POLICY IF EXISTS "platform logs owner read" ON public.platform_audit_logs;
CREATE POLICY "platform logs owner read"
ON public.platform_audit_logs
FOR SELECT TO authenticated
USING (private.is_sophal_platform_owner());

DROP POLICY IF EXISTS "platform logs owner delete" ON public.platform_audit_logs;
CREATE POLICY "platform logs owner delete"
ON public.platform_audit_logs
FOR DELETE TO authenticated
USING (private.is_sophal_platform_owner());

DROP POLICY IF EXISTS "platform deployments owner read" ON public.platform_deployments;
CREATE POLICY "platform deployments owner read"
ON public.platform_deployments
FOR SELECT TO authenticated
USING (private.is_sophal_platform_owner());

DROP POLICY IF EXISTS "platform deployments owner delete" ON public.platform_deployments;
CREATE POLICY "platform deployments owner delete"
ON public.platform_deployments
FOR DELETE TO authenticated
USING (private.is_sophal_platform_owner());

DROP POLICY IF EXISTS "platform security owner read" ON public.platform_security_events;
CREATE POLICY "platform security owner read"
ON public.platform_security_events
FOR SELECT TO authenticated
USING (private.is_sophal_platform_owner());

DROP POLICY IF EXISTS "platform security owner delete" ON public.platform_security_events;
CREATE POLICY "platform security owner delete"
ON public.platform_security_events
FOR DELETE TO authenticated
USING (private.is_sophal_platform_owner());

CREATE OR REPLACE FUNCTION public.owner_platform_metrics()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_company_id uuid := '496c6d2b-df22-4859-af96-48196b0a39c3'::uuid;
  v_database_size bigint;
  v_storage_size bigint;
BEGIN
  IF NOT private.has_company_access(v_company_id, ARRAY['owner']::text[]) THEN
    RAISE EXCEPTION 'Owner access required.'
      USING ERRCODE = '42501';
  END IF;

  v_database_size := pg_catalog.pg_database_size(pg_catalog.current_database());

  SELECT COALESCE(
    pg_catalog.sum(COALESCE(NULLIF(o.metadata->>'size', '')::bigint, 0)),
    0
  )::bigint
  INTO v_storage_size
  FROM storage.objects o;

  RETURN pg_catalog.jsonb_build_object(
    'generated_at', pg_catalog.now(),
    'database_name', pg_catalog.current_database(),
    'database_size_bytes', v_database_size,
    'database_size_pretty', pg_catalog.pg_size_pretty(v_database_size),
    'postgres_version', pg_catalog.current_setting('server_version'),
    'public_table_count', (
      SELECT pg_catalog.count(*)
      FROM pg_catalog.pg_class c
      JOIN pg_catalog.pg_namespace n ON n.oid = c.relnamespace
      WHERE n.nspname = 'public' AND c.relkind = 'r'
    ),
    'auth_user_count', (SELECT pg_catalog.count(*) FROM auth.users),
    'storage_bucket_count', (SELECT pg_catalog.count(*) FROM storage.buckets),
    'storage_object_count', (SELECT pg_catalog.count(*) FROM storage.objects),
    'storage_size_bytes', v_storage_size,
    'storage_by_bucket', COALESCE((
      SELECT pg_catalog.jsonb_agg(
        pg_catalog.jsonb_build_object(
          'bucket_id', b.id,
          'bucket_name', b.name,
          'public', b.public,
          'file_count', COALESCE(x.file_count, 0),
          'size_bytes', COALESCE(x.size_bytes, 0)
        ) ORDER BY b.name
      )
      FROM storage.buckets b
      LEFT JOIN (
        SELECT
          o.bucket_id,
          pg_catalog.count(*)::bigint AS file_count,
          pg_catalog.sum(COALESCE(NULLIF(o.metadata->>'size', '')::bigint, 0))::bigint AS size_bytes
        FROM storage.objects o
        GROUP BY o.bucket_id
      ) x ON x.bucket_id = b.id
    ), '[]'::jsonb),
    'largest_tables', COALESCE((
      SELECT pg_catalog.jsonb_agg(
        pg_catalog.jsonb_build_object(
          'table_name', top_rows.table_name,
          'size_bytes', top_rows.size_bytes,
          'size_pretty', top_rows.size_pretty,
          'estimated_rows', top_rows.estimated_rows
        ) ORDER BY top_rows.size_bytes DESC
      )
      FROM (
        SELECT
          c.relname AS table_name,
          pg_catalog.pg_total_relation_size(c.oid)::bigint AS size_bytes,
          pg_catalog.pg_size_pretty(pg_catalog.pg_total_relation_size(c.oid)) AS size_pretty,
          COALESCE(s.n_live_tup, 0)::bigint AS estimated_rows
        FROM pg_catalog.pg_class c
        JOIN pg_catalog.pg_namespace n ON n.oid = c.relnamespace
        LEFT JOIN pg_catalog.pg_stat_user_tables s
          ON s.schemaname = n.nspname AND s.relname = c.relname
        WHERE n.nspname = 'public' AND c.relkind = 'r'
        ORDER BY pg_catalog.pg_total_relation_size(c.oid) DESC
        LIMIT 10
      ) top_rows
    ), '[]'::jsonb)
  );
END;
$function$;

REVOKE ALL ON FUNCTION public.owner_platform_metrics() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.owner_platform_metrics() TO authenticated;
