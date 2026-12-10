-- Keep privileged database inspection out of the exposed public API schema.
ALTER FUNCTION public.owner_platform_metrics() SET SCHEMA private;

CREATE OR REPLACE FUNCTION private.owner_platform_metrics()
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
  IF (SELECT auth.uid()) IS NULL
     OR NOT private.has_company_access(v_company_id, ARRAY['owner']::text[]) THEN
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

REVOKE ALL ON FUNCTION private.owner_platform_metrics() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.owner_platform_metrics() TO authenticated;

CREATE OR REPLACE FUNCTION public.owner_platform_metrics()
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY INVOKER
SET search_path TO ''
AS $function$
  SELECT private.owner_platform_metrics();
$function$;

REVOKE ALL ON FUNCTION public.owner_platform_metrics() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.owner_platform_metrics() TO authenticated;
