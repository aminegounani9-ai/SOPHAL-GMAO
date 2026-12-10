-- Read-only snapshot of organization, personnel, role and access assignment tables.
-- No production rows are deleted or changed by this migration.
CREATE TABLE private.sophal_gmao_v2_backup_manifest_20261210 (
  source_table text PRIMARY KEY,
  snapshot_table text NOT NULL UNIQUE,
  row_count bigint NOT NULL,
  captured_at timestamptz NOT NULL DEFAULT now(),
  purpose text NOT NULL
);

DO $snapshot$
DECLARE
  source_name text;
  snapshot_name text;
  snapshot_count bigint;
  source_tables text[] := ARRAY[
    'companies',
    'company_members',
    'user_role_catalog',
    'user_role_assignments',
    'user_module_permissions',
    'user_scope_assignments',
    'effectif',
    'effectif_user_links',
    'effectif_unites',
    'engineering_legacy_scope_mappings',
    'org_managements',
    'org_sites',
    'org_units',
    'org_services',
    'org_departments',
    'warehouses',
    'warehouse_user_access',
    'warehouse_unit_assignments',
    'warehouse_service_assignments',
    'project_team_members'
  ];
BEGIN
  FOREACH source_name IN ARRAY source_tables LOOP
    IF to_regclass(format('public.%I', source_name)) IS NULL THEN
      RAISE EXCEPTION 'Required source table public.% is missing; snapshot aborted.', source_name;
    END IF;

    snapshot_name := 'sophal_gmao_v2_bak_20261210_' || source_name;
    EXECUTE format('CREATE TABLE private.%I AS TABLE public.%I', snapshot_name, source_name);
    EXECUTE format('SELECT count(*) FROM private.%I', snapshot_name) INTO snapshot_count;

    INSERT INTO private.sophal_gmao_v2_backup_manifest_20261210
      (source_table, snapshot_table, row_count, captured_at, purpose)
    VALUES
      (source_name, snapshot_name, snapshot_count, now(),
       'Phase 1 backup before SOPHAL GMAO V2 organization and access restructuring');
  END LOOP;
END;
$snapshot$;

REVOKE ALL ON TABLE private.sophal_gmao_v2_backup_manifest_20261210 FROM PUBLIC, anon, authenticated;
