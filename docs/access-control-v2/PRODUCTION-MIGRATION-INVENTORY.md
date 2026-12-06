# SOPHAL GMAO — Production migration source inventory

Read-only inventory captured on 2026-12-06 from `supabase_migrations.schema_migrations` in production project `hjuidamnavreywfguhww`.

## Verified facts

- Production records **31 applied migration versions**.
- The current `supabase/migrations` directory on `main` contains **21 SQL files**.
- Every applied record currently reports exactly one stored statement.
- The database retains the applied SQL statement text in `supabase_migrations.schema_migrations.statements`; its MD5 below is calculated over `array_to_string(statements, E'\\n')`.
- This is a read-only inventory. No migration, schema, data, or migration-history record was modified.

## Applied production inventory

| Version | Recorded name | Statements | Stored SQL MD5 |
|---|---|---:|---|
| 20261204150847 | restrict_rls_auto_enable_execution | 1 | df2f2884ebdd6e2454eaeb74b053ee14 |
| 20261204153039 | stock_pro_schema_foundation | 1 | 745be895fc1c9ffb7d61400a875f89af |
| 20261204153715 | engineering_schema_foundation | 1 | ef015bb644005fadf0121ab454e88f10 |
| 20261204154011 | engineering_stock_work_order_link_and_pm_completion | 1 | 89d41394f2ce6a9c51210269e212d4a3 |
| 20261204155017 | stock_pro_business_functions_and_policy_helpers | 1 | 0a4632349c2d22b87a778cf283278fa7 |
| 20261204155043 | stock_pro_role_and_scope_rls_policies | 1 | c98b28cb383adca994e5e04929b659e0 |
| 20261204155114 | stock_pro_integrity_and_audit_triggers | 1 | 66dd9438da47239f569af7e52a23301e |
| 20261204155234 | engineering_role_scoped_policies_and_pm_authorization | 1 | 2a84bdc0b337246ec4449776e05b6dcb |
| 20261204175958 | link_spare_part_details_to_products | 1 | 6bd3694684a97812ea956156764fe02a |
| 20261204181828 | add_spare_part_preferred_supplier_relation | 1 | afb60944eb993e60cee5bf4a5a9af425 |
| 20261204182125 | complete_spare_part_detail_relations | 1 | a0ae857105e08800cf92ae355df7a46b |
| 20261204184751 | link_engineering_records_to_canonical_equipment | 1 | 4ac52cbf0e808fc4b2e9f3811a61c17d |
| 20261204191619 | remove_returns_lots_suppliers_modules | 1 | 819173c1fae689ae413eb0df05fa4b8d |
| 20261204193203 | fix_spare_part_repair_product_relation | 1 | db7d4ef36023a68f71952b636a774e06 |
| 20261205105334 | secure_employee_login_and_atomic_engineering_workflows | 1 | 77a95c0623d1b2f3fcdcff550ec33866 |
| 20261205125514 | enforce_company_scoped_warehouse_engineering_links | 1 | c0918d3a7fcd022315d7c59bee8992e5 |
| 20261205125550 | enforce_company_scoped_organization_project_links | 1 | 534eb0224af1f17742d069d93604e1cd |
| 20261205125638 | enforce_company_tenant_roots | 1 | 4ecce1db2fe7e026a4a58999a8cf5a61 |
| 20261205125726 | enforce_remaining_warehouse_catalog_links | 1 | 564a0802a41cc7d5a4154c9bf8346490 |
| 20261205194904 | create_atomic_engineering_spare_part_request_link | 1 | eff23d00e1a96d5e443a6f3557f7d98e |
| 20261205195620 | create_atomic_engineering_spare_part_request_link | 1 | e7112db66698072c290508ad900fa7e2 |
| 20261205221404 | secure_manual_engineering_work_order_request_link | 1 | b719d57989dc30798b573992908fbc76 |
| 20261205221523 | enforce_manual_work_order_request_link_rls | 1 | 71a3f46ca46a122d55d52d5f6a4f5f9a |
| 20261205222430 | revoke_client_access_engineering_equipment_sync_nonces | 1 | f7d3f04252cc7026e9094519bdf5cbcf |
| 20261205222607 | enforce_company_membership_for_stock_and_project_team_rpc | 1 | fb6feaee50872fa3722e97907d07bd1a |
| 20261205223230 | route_legacy_engineering_request_rpc_through_secure_workflow | 1 | aa08195809763e11a30528a14c4a786c |
| 20261205231752 | revoke_public_truncate_client_roles | 1 | 39c863e7f1c0be5b3b2a9743434d9764 |
| 20261205232712 | restrict_stock_movement_insert_to_operation_permissions | 1 | 6d4215e0f88b0b2ed09ac461e87628f0 |
| 20261206063600 | validate_pm_technician_against_active_company_staff | 1 | 7d8d572f69b448702fac854ab263df8a |
| 20261206064101 | optimize_warehouse_user_access_rls_auth_initplan | 1 | c78310e34ae10c20ddf77fc215f7e55b |
| 20261206064310 | remove_duplicate_management_read_policies | 1 | cf95c5126cd8ebf808fd0ca94e2541ea |

## Reconciliation status — updated 2026-12-06

Exact SQL source recovery is complete for all 31 applied production records. Six match current repository files byte-for-byte; the remaining 25 are preserved under `docs/migration-reconciliation/applied-sql/` with verified Git blob SHA-1 values.

The current 21 repository migration files classify as:
- 6 byte-for-byte matches to production applied versions.
- 11 content-equivalent sources with filename/formatting/comment drift.
- 3 files whose effects are already present in production but have no corresponding migration ledger version.
- 1 untracked commercial/finance removal file that is incompatible with the current production catalog.

Fourteen applied production versions are archive-only. Three schema effects have unknown application provenance. One untracked SQL file has unresolved/unsafe deployment status. This means the **source archive is complete, but migration provenance is not fully reconciled**.

The complete mapping, catalog evidence, destructive-DDL review, and security preflight are documented in `docs/migration-reconciliation/PRODUCTION-RECONCILIATION.md`. Do not run `supabase db push`, repair migration versions, edit `schema_migrations`, or apply the V2 package until the remaining provenance and design reviews are closed.
