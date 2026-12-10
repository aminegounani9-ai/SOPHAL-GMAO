-- Move privileged RPC implementations out of the exposed public schema.
-- Keep the existing RPC names as SECURITY INVOKER wrappers. Each private
-- implementation retains its own auth.uid()/role/module/scope validation.

CREATE OR REPLACE FUNCTION public.sync_effectif_user_scopes(
  p_company_id uuid,
  p_effectif_id uuid,
  p_legacy_labels text[],
  p_replace boolean DEFAULT false
)
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_user_id uuid;
  v_job_title text;
  v_inserted integer := 0;
BEGIN
  IF (SELECT auth.uid()) IS NULL
     OR NOT private.has_company_role(p_company_id, ARRAY['owner','admin']::text[]) THEN
    RAISE EXCEPTION 'Not authorized to synchronize Personnel assignments';
  END IF;

  SELECT l.user_id, e.fonction
  INTO v_user_id, v_job_title
  FROM public.effectif_user_links l
  JOIN public.effectif e ON e.id = l.effectif_id AND e.company_id = l.company_id
  WHERE l.company_id = p_company_id AND l.effectif_id = p_effectif_id;

  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'No login account is linked to this Personnel record';
  END IF;

  IF p_replace THEN
    DELETE FROM public.user_scope_assignments usa
    WHERE usa.company_id = p_company_id
      AND usa.user_id = v_user_id
      AND usa.scope_type IN ('unit','service')
      AND (
        EXISTS (
          SELECT 1 FROM public.org_units u
          WHERE u.company_id = p_company_id AND u.id = usa.scope_id AND u.is_active
        )
        OR EXISTS (
          SELECT 1 FROM public.org_services s
          WHERE s.company_id = p_company_id AND s.id = usa.scope_id AND s.is_active
        )
      )
      AND NOT EXISTS (
        SELECT 1
        FROM public.engineering_legacy_scope_mappings m
        WHERE m.company_id = p_company_id
          AND m.legacy_label = ANY(COALESCE(p_legacy_labels, ARRAY[]::text[]))
          AND m.scope_type = usa.scope_type
          AND m.scope_id = usa.scope_id
      );
  END IF;

  INSERT INTO public.user_scope_assignments(
    company_id, user_id, job_title, scope_type, scope_id,
    can_view, can_create, can_edit, can_delete, can_approve,
    can_issue, can_receive, can_transfer, can_inventory,
    projects_can_view, projects_can_create, projects_can_edit,
    projects_can_delete, projects_can_approve
  )
  SELECT
    p_company_id, v_user_id, v_job_title, m.scope_type, m.scope_id,
    true, false, false, false, false,
    false, false, false, false,
    false, false, false, false, false
  FROM public.engineering_legacy_scope_mappings m
  WHERE m.company_id = p_company_id
    AND m.legacy_label = ANY(COALESCE(p_legacy_labels, ARRAY[]::text[]))
    AND m.scope_type IN ('unit','service')
  ON CONFLICT(company_id,user_id,scope_type,scope_id) DO NOTHING;

  GET DIAGNOSTICS v_inserted = ROW_COUNT;
  RETURN v_inserted;
END;
$function$;

DO $move$
DECLARE
  f record;
  v_call_args text;
  v_body text;
  v_sql text;
BEGIN
  FOR f IN
    SELECT
      p.oid,
      p.proname,
      pg_catalog.pg_get_function_identity_arguments(p.oid) AS identity_args,
      pg_catalog.pg_get_function_arguments(p.oid) AS full_args,
      pg_catalog.pg_get_function_result(p.oid) AS result_type,
      p.pronargs,
      p.proargnames,
      p.proretset
    FROM pg_catalog.pg_proc p
    JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public'
      AND p.prosecdef
      AND pg_catalog.has_function_privilege('authenticated', p.oid, 'EXECUTE')
      AND p.proname = ANY(ARRAY[
        'approve_inventory_count',
        'approve_stock_transfer',
        'complete_engineering_pm',
        'create_engineering_linked_spare_part_request',
        'create_spare_part_issue_request',
        'dispatch_stock_transfer',
        'link_engineering_spare_part_request_to_panne',
        'list_company_users_with_names',
        'list_engineering_assigned_staff',
        'list_spare_part_requester_scopes',
        'list_spare_part_requesters',
        'process_spare_part_request',
        'receive_stock_transfer',
        'reserve_spare_part',
        'save_warehouse_configuration',
        'set_spare_part_physical_stock',
        'sync_effectif_user_scopes',
        'update_spare_part_reservation'
      ])
    ORDER BY p.proname
  LOOP
    SELECT pg_catalog.string_agg(
      CASE
        WHEN arg_name IS NULL OR arg_name = '' THEN '$' || ordinality::text
        ELSE pg_catalog.quote_ident(arg_name)
      END,
      ', ' ORDER BY ordinality
    )
    INTO v_call_args
    FROM unnest(COALESCE(f.proargnames, ARRAY[]::text[]))
      WITH ORDINALITY AS args(arg_name, ordinality)
    WHERE ordinality <= f.pronargs;

    v_body := CASE
      WHEN f.proretset THEN pg_catalog.format(
        'SELECT * FROM private.%I(%s)',
        f.proname,
        COALESCE(v_call_args, '')
      )
      ELSE pg_catalog.format(
        'SELECT private.%I(%s)',
        f.proname,
        COALESCE(v_call_args, '')
      )
    END;

    EXECUTE pg_catalog.format(
      'ALTER FUNCTION public.%I(%s) SET SCHEMA private',
      f.proname,
      f.identity_args
    );

    v_sql := pg_catalog.format(
      'CREATE OR REPLACE FUNCTION public.%I(%s) RETURNS %s LANGUAGE sql VOLATILE SECURITY INVOKER SET search_path TO '''' AS %L',
      f.proname,
      f.full_args,
      f.result_type,
      v_body
    );
    EXECUTE v_sql;

    EXECUTE pg_catalog.format(
      'REVOKE ALL ON FUNCTION private.%I(%s) FROM PUBLIC, anon',
      f.proname,
      f.identity_args
    );
    EXECUTE pg_catalog.format(
      'GRANT EXECUTE ON FUNCTION private.%I(%s) TO authenticated',
      f.proname,
      f.identity_args
    );
    EXECUTE pg_catalog.format(
      'REVOKE ALL ON FUNCTION public.%I(%s) FROM PUBLIC, anon',
      f.proname,
      f.identity_args
    );
    EXECUTE pg_catalog.format(
      'GRANT EXECUTE ON FUNCTION public.%I(%s) TO authenticated',
      f.proname,
      f.identity_args
    );
  END LOOP;
END;
$move$;
