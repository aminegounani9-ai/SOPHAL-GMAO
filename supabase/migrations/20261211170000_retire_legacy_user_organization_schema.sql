do $$
declare v_count bigint;
begin
  if to_regclass('private.sophal_gmao_v2_pre_iam_20261211_user_invitations') is null then
    execute 'create table private.sophal_gmao_v2_pre_iam_20261211_user_invitations as table public.user_invitations';
  end if;
  if not exists(select 1 from private.sophal_gmao_v2_pre_iam_backup_manifest_20261211 where source_table='user_invitations') then
    execute 'select count(*) from private.sophal_gmao_v2_pre_iam_20261211_user_invitations' into v_count;
    insert into private.sophal_gmao_v2_pre_iam_backup_manifest_20261211(source_table,snapshot_table,row_count,captured_at,purpose)
    values('user_invitations','sophal_gmao_v2_pre_iam_20261211_user_invitations',v_count,now(),'Archive before retiring legacy invitation table');
  end if;
  if to_regclass('private.sophal_gmao_v2_pre_iam_20261211_engineering_legacy_scope_mappings') is null then
    execute 'create table private.sophal_gmao_v2_pre_iam_20261211_engineering_legacy_scope_mappings as table public.engineering_legacy_scope_mappings';
  end if;
  if not exists(select 1 from private.sophal_gmao_v2_pre_iam_backup_manifest_20261211 where source_table='engineering_legacy_scope_mappings') then
    execute 'select count(*) from private.sophal_gmao_v2_pre_iam_20261211_engineering_legacy_scope_mappings' into v_count;
    insert into private.sophal_gmao_v2_pre_iam_backup_manifest_20261211(source_table,snapshot_table,row_count,captured_at,purpose)
    values('engineering_legacy_scope_mappings','sophal_gmao_v2_pre_iam_20261211_engineering_legacy_scope_mappings',v_count,now(),'Archive obsolete Personnel label-to-legacy-scope mappings; assignments are reset in IAM V2');
  end if;
  if (select count(*) from public.effectif) <> (select row_count from private.sophal_gmao_v2_pre_iam_backup_manifest_20261211 where source_table='effectif') then raise exception 'Legacy Personnel count differs from snapshot.'; end if;
  if (select count(*) from public.effectif_user_links) <> (select row_count from private.sophal_gmao_v2_pre_iam_backup_manifest_20261211 where source_table='effectif_user_links') then raise exception 'Legacy Personnel links count differs from snapshot.'; end if;
  if (select count(*) from public.effectif_unites) <> (select row_count from private.sophal_gmao_v2_pre_iam_backup_manifest_20261211 where source_table='effectif_unites') then raise exception 'Legacy Personnel assignments count differs from snapshot.'; end if;
  if (select count(*) from public.user_scope_assignments) <> (select row_count from private.sophal_gmao_v2_pre_iam_backup_manifest_20261211 where source_table='user_scope_assignments') then raise exception 'Legacy user scopes count differs from snapshot.'; end if;
  if (select count(*) from public.user_module_permissions) <> (select row_count from private.sophal_gmao_v2_pre_iam_backup_manifest_20261211 where source_table='user_module_permissions') then raise exception 'Legacy user permissions count differs from snapshot.'; end if;
  if (select count(*) from public.user_role_assignments) <> (select row_count from private.sophal_gmao_v2_pre_iam_backup_manifest_20261211 where source_table='user_role_assignments') then raise exception 'Legacy role assignments count differs from snapshot.'; end if;
  if (select count(*) from public.user_role_catalog) <> (select row_count from private.sophal_gmao_v2_pre_iam_backup_manifest_20261211 where source_table='user_role_catalog') then raise exception 'Legacy role catalog count differs from snapshot.'; end if;
  if (select count(*) from public.warehouse_user_access) <> (select row_count from private.sophal_gmao_v2_pre_iam_backup_manifest_20261211 where source_table='warehouse_user_access') then raise exception 'Legacy warehouse access count differs from snapshot.'; end if;
  if (select count(*) from public.engineering_legacy_scope_mappings) <> (select row_count from private.sophal_gmao_v2_pre_iam_backup_manifest_20261211 where source_table='engineering_legacy_scope_mappings') then raise exception 'Engineering legacy scope mappings differ from snapshot.'; end if;
  if (select count(*) from public.iam_personnel) <> (select count(*) from public.effectif) then raise exception 'IAM Personnel migration parity check failed.'; end if;
  if (select count(*) from public.iam_user_personnel_links) <> (select count(*) from public.effectif_user_links) then raise exception 'IAM Personnel account-link parity check failed.'; end if;
  if (select count(*) from public.iam_org_nodes) <> ((select count(*) from public.org_managements)+(select count(*) from public.org_sites)+(select count(*) from public.org_departments)+(select count(*) from public.org_services)+(select count(*) from public.org_units)) then raise exception 'IAM organization node migration parity check failed.'; end if;
  if (select count(*) from public.company_members) <> 124 then raise exception 'Unexpected company membership count; abort legacy retirement.'; end if;
  if (select count(*) from public.iam_assignments) <> 0 then raise exception 'New IAM assignments must remain empty at cutover.'; end if;
  if (select count(*) from public.iam_warehouse_access) <> 0 then raise exception 'New IAM warehouse access must remain empty at cutover.'; end if;
end $$;

drop policy if exists pm_programmees_read_scoped on public.pm_programmees;
create policy pm_programmees_read_scoped on public.pm_programmees for select to authenticated using (
 private.has_module_permission(company_id,array['engPm','engDashboard','engStats'],'view') and (
  (equipment_id is not null and private.can_view_org_equipment(company_id,equipment_id))
  or (equipment_id is null and nullif(btrim(machine_tag),'') is not null and private.can_access_equipment_tag(company_id,machine_tag,'view'))
  or (equipment_id is null and nullif(btrim(machine_tag),'') is not null
   and not exists(select 1 from public.org_equipment e where e.company_id=pm_programmees.company_id and e.equipment_tag=pm_programmees.machine_tag)
   and exists(select 1 from public.iam_org_nodes n where n.company_id=pm_programmees.company_id and n.node_type='unit'
    and (upper(regexp_replace(coalesce(n.code,''),'[^A-Z0-9]','','g'))=upper(regexp_replace(pm_programmees.unite,'[^A-Z0-9]','','g'))
      or upper(regexp_replace(coalesce(n.name,''),'[^A-Z0-9]','','g'))=upper(regexp_replace(pm_programmees.unite,'[^A-Z0-9]','','g')))
    and private.iam_user_can_view_org_node(n.company_id,n.id)))
 ));
drop policy if exists pm_realisees_read_scoped on public.pm_realisees;
create policy pm_realisees_read_scoped on public.pm_realisees for select to authenticated using (
 private.has_module_permission(company_id,array['engPm','engDashboard','engStats'],'view') and (
  (equipment_id is not null and private.can_view_org_equipment(company_id,equipment_id))
  or (equipment_id is null and nullif(btrim(machine_tag),'') is not null and private.can_access_equipment_tag(company_id,machine_tag,'view'))
  or (equipment_id is null and nullif(btrim(machine_tag),'') is not null
   and not exists(select 1 from public.org_equipment e where e.company_id=pm_realisees.company_id and e.equipment_tag=pm_realisees.machine_tag)
   and exists(select 1 from public.iam_org_nodes n where n.company_id=pm_realisees.company_id and n.node_type='unit'
    and (upper(regexp_replace(coalesce(n.code,''),'[^A-Z0-9]','','g'))=upper(regexp_replace(pm_realisees.unite,'[^A-Z0-9]','','g'))
      or upper(regexp_replace(coalesce(n.name,''),'[^A-Z0-9]','','g'))=upper(regexp_replace(pm_realisees.unite,'[^A-Z0-9]','','g')))
    and private.iam_user_can_view_org_node(n.company_id,n.id)))
 ));
drop policy if exists spare_part_unit_assignments_select on public.spare_part_unit_assignments;
create policy spare_part_unit_assignments_select on public.spare_part_unit_assignments for select to authenticated
using(private.has_module_permission(company_id,array['spareParts','products','requests'],'view') and private.iam_user_can_view_org_node(company_id,org_node_id));

drop trigger if exists validate_org_equipment_hierarchy on public.org_equipment;
drop trigger if exists validate_warehouse_org_hierarchy on public.warehouses;

drop table public.user_invitations;
drop table public.user_scope_assignments;
drop table public.user_module_permissions;
drop table public.user_role_assignments;
drop table public.user_role_catalog;
drop table public.warehouse_user_access;
drop table public.effectif_user_links;
drop table public.effectif_unites;
drop table public.effectif;
drop table public.engineering_legacy_scope_mappings;
drop table public.org_departments,public.org_units,public.org_services,public.org_sites,public.org_managements;

drop function if exists public.sync_effectif_user_scopes(uuid,uuid,text[],boolean);
drop function if exists private.sync_effectif_user_scopes(uuid,uuid,text[],boolean);
drop function if exists private.can_delegate_user_scope_assignment(uuid,uuid,text,uuid,boolean,boolean,boolean,boolean,boolean,boolean,boolean,boolean,boolean,boolean,boolean,boolean,boolean);
drop function if exists private.can_view_user_role_assignments(uuid,uuid);
drop function if exists private.user_role_rank(uuid,uuid);
drop function if exists private.validate_scope_assignment();
drop function if exists private.validate_user_scope_assignment_target();
drop function if exists private.validate_warehouse_user_access();
drop function if exists private.validate_org_hierarchy();
drop function if exists private.capture_effectif_history();
drop function if exists private.touch_effectif_updated_at();
drop function if exists private.validate_effectif_lifecycle();

do $$
declare r record;
begin
 for r in select snapshot_table from private.sophal_gmao_v2_pre_iam_backup_manifest_20261211 loop
  execute format('alter table private.%I enable row level security',r.snapshot_table);
  execute format('revoke all on table private.%I from anon,authenticated',r.snapshot_table);
 end loop;
 alter table private.sophal_gmao_v2_pre_iam_backup_manifest_20261211 enable row level security;
 revoke all on table private.sophal_gmao_v2_pre_iam_backup_manifest_20261211 from anon,authenticated;
end $$;
