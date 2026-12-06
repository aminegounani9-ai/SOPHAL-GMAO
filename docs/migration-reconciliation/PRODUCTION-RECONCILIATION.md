# Production migration reconciliation — 2026-12-06

## Scope and method

Read-only inspection of production project `hjuidamnavreywfguhww`, table `supabase_migrations.schema_migrations`, compared with branch `main` of `aminegounani9-ai/SOPHAL-GMAO`.

- Production: **31 applied migration records**.
- Current repository: **21 files** under `supabase/migrations`.
- Exact byte-for-byte Git blob matches: **6**.
- Remaining production records: **25**; their exact SQL has now been archived under `applied-sql/` and the archive blob hashes match the stored production SQL.
- Current repository migration files not an exact blob match to any production record: **15**. This is a content/provenance reconciliation issue, not proof that those files were never applied.

The SQL source was recovered by reading `array_to_string(statements, E'\\n')` and creating Git blobs. The Git blob SHA-1 was compared with the production SQL's independently computed Git blob SHA-1. For all 25 archived files, the hashes match exactly.

## Six exact source-file matches

| Production version | Production migration name | Repository source file |
|---|---|---|
| 20261205125514 | enforce_company_scoped_warehouse_engineering_links | `supabase/migrations/20261205130000_enforce_company_scoped_warehouse_engineering_links.sql` |
| 20261205125550 | enforce_company_scoped_organization_project_links | `supabase/migrations/20261205133000_enforce_company_scoped_organization_project_links.sql` |
| 20261205125638 | enforce_company_tenant_roots | `supabase/migrations/20261205140000_enforce_company_tenant_roots.sql` |
| 20261205125726 | enforce_remaining_warehouse_catalog_links | `supabase/migrations/20261205143000_enforce_remaining_warehouse_catalog_links.sql` |
| 20261205222607 | enforce_company_membership_for_stock_and_project_team_rpc | `supabase/migrations/20261205222607_enforce_company_membership_for_stock_and_project_team_rpc.sql` |
| 20261205232712 | restrict_stock_movement_insert_to_operation_permissions | `supabase/migrations/20261205232712_restrict_stock_movement_insert_to_operation_permissions.sql` |

## Archived production SQL

The following 25 production versions are preserved in `applied-sql/` using their production version and name:

| Version | Name | Archive file |
|---|---|---|
| 20261204150847 | restrict_rls_auto_enable_execution | `20261204150847_restrict_rls_auto_enable_execution.sql` |
| 20261204153039 | stock_pro_schema_foundation | `20261204153039_stock_pro_schema_foundation.sql` |
| 20261204153715 | engineering_schema_foundation | `20261204153715_engineering_schema_foundation.sql` |
| 20261204154011 | engineering_stock_work_order_link_and_pm_completion | `20261204154011_engineering_stock_work_order_link_and_pm_completion.sql` |
| 20261204155017 | stock_pro_business_functions_and_policy_helpers | `20261204155017_stock_pro_business_functions_and_policy_helpers.sql` |
| 20261204155043 | stock_pro_role_and_scope_rls_policies | `20261204155043_stock_pro_role_and_scope_rls_policies.sql` |
| 20261204155114 | stock_pro_integrity_and_audit_triggers | `20261204155114_stock_pro_integrity_and_audit_triggers.sql` |
| 20261204155234 | engineering_role_scoped_policies_and_pm_authorization | `20261204155234_engineering_role_scoped_policies_and_pm_authorization.sql` |
| 20261204175958 | link_spare_part_details_to_products | `20261204175958_link_spare_part_details_to_products.sql` |
| 20261204181828 | add_spare_part_preferred_supplier_relation | `20261204181828_add_spare_part_preferred_supplier_relation.sql` |
| 20261204182125 | complete_spare_part_detail_relations | `20261204182125_complete_spare_part_detail_relations.sql` |
| 20261204184751 | link_engineering_records_to_canonical_equipment | `20261204184751_link_engineering_records_to_canonical_equipment.sql` |
| 20261204191619 | remove_returns_lots_suppliers_modules | `20261204191619_remove_returns_lots_suppliers_modules.sql` |
| 20261204193203 | fix_spare_part_repair_product_relation | `20261204193203_fix_spare_part_repair_product_relation.sql` |
| 20261205105334 | secure_employee_login_and_atomic_engineering_workflows | `20261205105334_secure_employee_login_and_atomic_engineering_workflows.sql` |
| 20261205194904 | create_atomic_engineering_spare_part_request_link | `20261205194904_create_atomic_engineering_spare_part_request_link.sql` |
| 20261205195620 | create_atomic_engineering_spare_part_request_link | `20261205195620_create_atomic_engineering_spare_part_request_link.sql` |
| 20261205221404 | secure_manual_engineering_work_order_request_link | `20261205221404_secure_manual_engineering_work_order_request_link.sql` |
| 20261205221523 | enforce_manual_work_order_request_link_rls | `20261205221523_enforce_manual_work_order_request_link_rls.sql` |
| 20261205222430 | revoke_client_access_engineering_equipment_sync_nonces | `20261205222430_revoke_client_access_engineering_equipment_sync_nonces.sql` |
| 20261205223230 | route_legacy_engineering_request_rpc_through_secure_workflow | `20261205223230_route_legacy_engineering_request_rpc_through_secure_workflow.sql` |
| 20261205231752 | revoke_public_truncate_client_roles | `20261205231752_revoke_public_truncate_client_roles.sql` |
| 20261206063600 | validate_pm_technician_against_active_company_staff | `20261206063600_validate_pm_technician_against_active_company_staff.sql` |
| 20261206064101 | optimize_warehouse_user_access_rls_auth_initplan | `20261206064101_optimize_warehouse_user_access_rls_auth_initplan.sql` |
| 20261206064310 | remove_duplicate_management_read_policies | `20261206064310_remove_duplicate_management_read_policies.sql` |

## Fifteen repository-only migration blobs requiring review

These current files did not match any production SQL blob exactly:

- `20261204193000_remove_commercial_finance_modules.sql`
- `20261204210000_remove_returns_lots_suppliers_modules.sql`
- `20261204_engineering_form_id_defaults.sql`
- `20261204_engineering_reference_lists.sql`
- `20261205110000_secure_employee_login_and_atomic_engineering_workflows.sql`
- `20261205153000_prevent_negative_stock_movements.sql`
- `20261205200000_create_atomic_engineering_spare_part_request_link.sql`
- `20261205221404_secure_manual_engineering_work_order_request_link.sql`
- `20261205221523_enforce_manual_work_order_request_link_rls.sql`
- `20261205222430_revoke_client_access_engineering_equipment_sync_nonces.sql`
- `20261205223230_route_legacy_engineering_request_rpc_through_secure_workflow.sql`
- `20261205231752_revoke_public_truncate_client_roles.sql`
- `20261206063600_validate_pm_technician_against_active_company_staff.sql`
- `20261206064101_optimize_warehouse_user_access_rls_initplan.sql`
- `20261206064310_remove_duplicate_management_read_policies.sql`

Next review must compare these files against the archived production SQL and the complete Git history to classify each as renamed, edited-after-apply, superseded, or genuinely repository-only. In particular, preserve both production records named `create_atomic_engineering_spare_part_request_link` as distinct versions.

## Explicitly not done

- No production SQL was executed.
- No `supabase_migrations.schema_migrations` row was inserted, updated, deleted, or repaired.
- No production table, policy, function, grant, Auth account, or operational record was changed.
- No migration file was replayed or pushed.

## Repository-only migration file classification

The 15 current migration files that did not match a production blob were compared with the recovered archive and read-only production catalog state.

### Eleven files are content-equivalent to applied production SQL

The comparisons below ignore SQL whitespace/comments and account for the current filename being different from the production migration version. These are historical source matches, not new migrations to run:

| Current repository file | Applied production version |
|---|---|
| `20261204210000_remove_returns_lots_suppliers_modules.sql` | 20261204191619 |
| `20261205110000_secure_employee_login_and_atomic_engineering_workflows.sql` | 20261205105334 |
| `20261205200000_create_atomic_engineering_spare_part_request_link.sql` | 20261205195620 (the second same-name production record) |
| `20261205221404_secure_manual_engineering_work_order_request_link.sql` | 20261205221404 |
| `20261205221523_enforce_manual_work_order_request_link_rls.sql` | 20261205221523 |
| `20261205222430_revoke_client_access_engineering_equipment_sync_nonces.sql` | 20261205222430 |
| `20261205223230_route_legacy_engineering_request_rpc_through_secure_workflow.sql` | 20261205223230 |
| `20261205231752_revoke_public_truncate_client_roles.sql` | 20261205231752 |
| `20261206063600_validate_pm_technician_against_active_company_staff.sql` | 20261206063600 |
| `20261206064101_optimize_warehouse_user_access_rls_initplan.sql` | 20261206064101 |
| `20261206064310_remove_duplicate_management_read_policies.sql` | 20261206064310 |

The PM-validation file differs in formatting/whitespace; review of the function body shows the same validation and authorization logic. The TRUNCATE migration has explanatory comments added in the repository; its executable statements match the archived production SQL. The 20261205200000 file matches the later 20261205195620 version, not the earlier 20261205194904 version. Those two production records are distinct and must remain distinct.

### Three repository files have effects already present in production, but no matching migration ledger version

These are schema-drift/provenance findings. They may have been applied manually or through another SQL path. **Do not replay them**:

1. `20261204_engineering_form_id_defaults.sql`: all four named sequences exist and are owned by postgres; the `id` defaults on `engineering_part_refs`, `machine_pieces`, `panne_pieces`, and `sop` point to those sequences.
2. `20261204_engineering_reference_lists.sql`: `public.ref_listes` exists with the expected columns, company FK, unique(company_id,type_liste,valeur), supporting index, RLS enabled, and the expected member-read/admin-insert/admin-update policies.
3. `20261205153000_prevent_negative_stock_movements.sql`: `private.enforce_nonnegative_stock_movement()` and trigger `trg_guard_nonnegative_stock_movement` exist on `public.stock_movements` with the expected BEFORE INSERT/UPDATE event definition.

These effects are confirmed in the live catalog, but the 31-row migration ledger contains no corresponding version/name. Their application provenance remains unresolved.

### One repository migration is stale/incompatible with current production

`20261204193000_remove_commercial_finance_modules.sql` has no matching production ledger entry. Its SQL attempts to alter `public.stock_returns` and create supplier-return functionality. Read-only catalog checks show that `stock_returns`, `suppliers`, and the commercial/finance tables/functions it targets are absent in production. The earlier applied migration `20261204191619_remove_returns_lots_suppliers_modules` explicitly removed stock returns, lots, and suppliers. This current file is therefore not a safe production candidate and must not be applied or used to recreate removed modules.

### Fourteen applied production migrations remain archive-only

Fourteen archived production versions have no current repository source file mapped to them. Their exact SQL is preserved in `applied-sql/`; they must be reviewed as historical migrations before any new migration planning. This includes the first `create_atomic_engineering_spare_part_request_link` record (20261205194904), which is distinct from the later 20261205195620 record.

## Reconciliation conclusion

- Every one of the 31 production migration SQL payloads is now preserved either as one of the six exact current-source matches or as an exact archived SQL file.
- Eleven additional current files are content-equivalent to applied production migrations despite filename/formatting drift.
- Three current migration files have effects already present in production without a corresponding ledger record.
- One current migration file is stale/incompatible with the production schema.
- No migration should be pushed, replayed, repaired, or inserted into the ledger until the three provenance gaps and the fourteen archive-only historical sources have been reviewed and a separately approved migration plan exists.
