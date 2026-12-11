-- Immutable point-in-time data snapshot before the IAM v2 rebuild.
-- This migration is additive only. It does not change live application tables.
create table private.sophal_gmao_v2_pre_iam_backup_manifest_20261211 (
  source_table text primary key,
  snapshot_table text not null unique,
  row_count bigint not null,
  captured_at timestamptz not null default now(),
  purpose text not null
);

do $$
declare
  source_name text;
  snapshot_name text;
  captured_rows bigint;
begin
  foreach source_name in array array[
    'company_members',
    'user_role_catalog',
    'user_role_assignments',
    'user_module_permissions',
    'user_scope_assignments',
    'effectif',
    'effectif_user_links',
    'effectif_unites',
    'org_managements',
    'org_sites',
    'org_departments',
    'org_services',
    'org_units',
    'warehouse_user_access',
    'warehouse_unit_assignments',
    'warehouse_service_assignments',
    'warehouses',
    'project_team_members',
    'project_task_assignees',
    'org_equipment',
    'projects',
    'spare_part_details',
    'spare_part_requests'
  ]
  loop
    snapshot_name := 'sophal_gmao_v2_pre_iam_20261211_' || source_name;
    if to_regclass('private.' || quote_ident(snapshot_name)) is not null then
      raise exception 'Snapshot already exists: %', snapshot_name;
    end if;
    execute format('create table private.%I as table public.%I', snapshot_name, source_name);
    execute format('select count(*) from private.%I', snapshot_name) into captured_rows;
    insert into private.sophal_gmao_v2_pre_iam_backup_manifest_20261211
      (source_table, snapshot_table, row_count, purpose)
    values
      (source_name, snapshot_name, captured_rows,
       'Point-in-time snapshot before SOPHAL GMAO V2 IAM and organization rebuild');
    execute format('revoke all on table private.%I from anon, authenticated', snapshot_name);
  end loop;
end $$;

revoke all on table private.sophal_gmao_v2_pre_iam_backup_manifest_20261211 from anon, authenticated;
