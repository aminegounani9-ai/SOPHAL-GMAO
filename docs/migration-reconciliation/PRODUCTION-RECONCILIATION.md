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

## Historical destructive DDL review

A scan of all 25 archived production SQL payloads found one applied migration containing table/column drops:

Production version `20261204191619` (`remove_returns_lots_suppliers_modules`) contains:
- `DROP TABLE IF EXISTS`: `stock_return_items`, `stock_returns`, `stock_lots`, `spare_part_supplier_quotes`, `suppliers`.
- `DROP COLUMN IF EXISTS`: `spare_part_details.preferred_supplier_id`, `products.track_lots`, `stock_movements.lot_id`, `stock_serial_numbers.lot_id`.
- Related policies, triggers, functions, and constraints are also removed/replaced.

Read-only catalog inspection confirms those five tables and four columns are absent in the current production schema. The migration SQL contains no `TRUNCATE` statement. The current catalog cannot establish whether those tables contained records before the historical drop; no pre-drop row-count evidence was found in the migration ledger. This is an already-applied historical change, not an action performed during this audit. Do not replay it.

The other 24 archived payloads contain no `DROP TABLE` or `DROP COLUMN` statements. The stock movement permission migration named `20261205231752` uses `REVOKE TRUNCATE` (revoking a privilege), not a `TRUNCATE` data operation.

## Additional source/provenance observations

- Production version `20261204150847` is named `restrict_rls_auto_enable_execution`; its exact SQL revokes EXECUTE on `public.rls_auto_enable()` from PUBLIC, anon, and authenticated.
- Production contains two distinct records named `create_atomic_engineering_spare_part_request_link`: `20261205194904` and `20261205195620`. Their SQL differs; the earlier function is SECURITY INVOKER, while the later one is SECURITY DEFINER. The current repository migration corresponds to the later version.
- The current `20261204193000_remove_commercial_finance_modules.sql` has no matching ledger version. Production lacks the commercial/finance tables it targets, but it also lacks `stock_returns`, which the file attempts to alter and use for supplier-return functionality. Its execution provenance cannot be established from the migration ledger/catalog alone; it is not a safe replay candidate.
- The three other no-ledger files with confirmed effects were checked against catalog state: sequence ownership/defaults for Engineering IDs, `ref_listes` schema/RLS, and the nonnegative stock movement function/trigger are all present. Their original application path remains unknown.

## Validation boundary

The historical SQL has been recovered and source drift classified, but **migration provenance is not fully closed**: three schema effects have no ledger version, the commercial-module removal file is untracked and incompatible with the current catalog, and fourteen applied SQL payloads have no current repository source file. No migration push/repair or production change is authorized by this audit.

### Ledger-content search for untracked effects

A read-only text search across all 31 stored migration SQL payloads found no applied migration statement mentioning `ref_listes`, the four explicit Engineering ID sequence names, `private.enforce_nonnegative_stock_movement`, or `trg_guard_nonnegative_stock_movement`. The catalog confirms those effects exist. Their provenance is therefore outside the recorded 31 SQL payloads (for example, a manual SQL-editor execution or a different untracked deployment path); the exact origin cannot be established from current database metadata.

The same search found only version `20261204191619` with `DROP TABLE` statements in the recorded migration SQL. It drops the five stock-return/lot/supplier tables listed above. No recorded migration SQL drops `customers`, `expenses`, or `sales`, although those tables are absent from the current catalog. The repository-only commercial/finance removal file contains those drops, but no matching ledger record exists. This is another untracked schema-provenance gap; do not infer that the exact file was executed merely from the current absence of the tables.

The sequence ownership relation was verified with `pg_get_serial_sequence` for all four Engineering ID columns. The `ref_listes` catalog check verified its RLS flag, company FK, unique constraint, index, and the three expected policies and predicates. The stock guard catalog check verified the function and the BEFORE INSERT/UPDATE trigger.

## Read-only RLS and TRUNCATE privilege preflight

A catalog-only security check after the migration reconciliation found:

- **65/65** public tables have RLS enabled; none are RLS-disabled.
- **214** public RLS policies exist; all 214 target `authenticated`. There are **0** policies targeting `anon` or `public`.
- `public.engineering_equipment_sync_nonces` has RLS enabled and no policies (default deny). `anon` and `authenticated` have no SELECT/INSERT/UPDATE/DELETE/TRUNCATE privileges on it; `service_role` has the expected server-side privileges.
- Existing public tables: **0/65** grant TRUNCATE to `anon` or `authenticated`.
- All current public constraints inspected are validated (no `convalidated=false` constraints).

### Remaining default-privilege issue

The default ACL for tables created by `postgres` in schema `public` does not grant TRUNCATE to `anon` or `authenticated`. However, the default ACL for tables created by `supabase_admin` still grants TRUNCATE to both roles (along with other table privileges). This matches the limitation already noted in the current repository migration comments for `20261205231752_revoke_public_truncate_client_roles`.

This does **not** mean existing tables currently grant TRUNCATE (the catalog check found zero). It is a future-table privilege risk for tables created by `supabase_admin`. Correcting the `supabase_admin` default ACL requires an authorized session/privilege path that is not available through the current migration executor. No change was attempted; this must be handled in a separately reviewed security change.


## Addendum — 7 December 2026

Production migration `20261207145917_add_engineering_people_module_and_scope_read` was applied successfully to target project `hjuidamnavreywfguhww`. The exact SQL is committed at:

- `supabase/migrations/20261207145917_add_engineering_people_module_and_scope_read.sql`
- `docs/migration-reconciliation/applied-sql/20261207145917_add_engineering_people_module_and_scope_read.sql`

The migration adds the `engPeople` permission key, extends scoped read policies for the canonical organisation/equipment hierarchy, and updates the Engineering staff lookup to honor management, site, service, department and unit scopes. It does not insert or delete business records or automatically grant user permissions.

Read-only inventory at the time of this first addendum: 42 production-applied migration records, 32 repository migration files, and 34 archived production SQL files. After the department-scope and hierarchical-inheritance migrations below, the current inventory is 44 production-applied records, 34 repository migration files, and 36 archived SQL files. The earlier reconciliation figures above remain the historical 6 December snapshot; additional production SQL provenance reconciliation is still required.


## Addendum — department assignment scope, 7 December 2026

Production migration `20261207151419_allow_department_scope_assignments` was applied successfully. It extends the polymorphic user-scope check constraint to include `department`, matching the existing validation trigger and scope-authorization helper. The matching migration and applied-SQL archive are committed in the repository. Existing assignments were preserved; the read-only audit found no invalid scope references.


## Addendum — hierarchical management and department inheritance, 7 December 2026

Production migration `20261207151845_inherit_management_and_department_scope_access` was applied successfully. It updates the RLS helper functions so management-level assignments inherit to their sites, services, departments, units, equipment and warehouses, while department-level assignments inherit to their parent and child scope records. The `org_managements_member_read` policy now also recognizes `engPeople` and direct management assignment. Existing scope assignments and operational records were not modified.

The migration is tracked in `supabase/migrations/20261207151845_inherit_management_and_department_scope_access.sql` and archived in `docs/migration-reconciliation/applied-sql/20261207151845_inherit_management_and_department_scope_access.sql`.
