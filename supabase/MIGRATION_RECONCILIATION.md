# SOPHAL GMAO — Migration reconciliation (read-only audit)

Audit target: Supabase project `hjuidamnavreywfguhww` and GitHub repository `aminegounani9-ai/SOPHAL-GMAO`, branch `main`.

Audit performed: 2026-12-05. This document records observed state only. No migration was replayed, repaired, marked applied, renamed, or removed during this audit.

## Executive summary

- Supabase records **26 applied migration rows**.
- GitHub `supabase/migrations/` contains **16 SQL files**.
- **13 applied database migration names have no exact-name SQL file in the current repository**.
- **4 repository SQL files do not have an exact version/name entry in Supabase history**.
- One database migration name, `create_atomic_engineering_spare_part_request_link`, appears twice in Supabase history (versions `20261205194904` and `20261205195620`) but only one corresponding SQL file is currently present.
- One repository file, `20261204210000_remove_returns_lots_suppliers_modules.sql`, has the same base name as applied migration `20261204191619_remove_returns_lots_suppliers_modules`, but its timestamp differs. Treat this as a candidate mapping, not proof that the SQL bytes are identical.

## Applied Supabase migrations without an exact-name repository file

These rows exist in `supabase_migrations.schema_migrations` but no current SQL filename has the same migration name:

| Version | Applied name |
|---|---|
| 20261204150847 | restrict_rls_auto_enable_execution |
| 20261204153039 | stock_pro_schema_foundation |
| 20261204153715 | engineering_schema_foundation |
| 20261204154011 | engineering_stock_work_order_link_and_pm_completion |
| 20261204155017 | stock_pro_business_functions_and_policy_helpers |
| 20261204155043 | stock_pro_role_and_scope_rls_policies |
| 20261204155114 | stock_pro_integrity_and_audit_triggers |
| 20261204155234 | engineering_role_scoped_policies_and_pm_authorization |
| 20261204175958 | link_spare_part_details_to_products |
| 20261204181828 | add_spare_part_preferred_supplier_relation |
| 20261204182125 | complete_spare_part_detail_relations |
| 20261204184751 | link_engineering_records_to_canonical_equipment |
| 20261204193203 | fix_spare_part_repair_product_relation |

Do not fabricate replacement SQL or replay these versions. Recover the original migration sources from a trusted repository backup/export if available. If they cannot be recovered, document the unrecoverable baseline and create a separately reviewed schema snapshot/baseline strategy.

## Repository SQL files without an exact applied version/name entry

| Repository file | Read-only state check |
|---|---|
| `20261204193000_remove_commercial_finance_modules.sql` | Its seven commercial/finance tables were not present in the target schema check. Do not replay its DROP operations. |
| `20261204_engineering_form_id_defaults.sql` | All four checked Engineering ID columns already have defaults. Do not replay sequence resets without reviewing current sequence values and table data. |
| `20261204_engineering_reference_lists.sql` | `public.ref_listes` already exists. Do not replay the table/policy creation as a new migration. |
| `20261205153000_prevent_negative_stock_movements.sql` | The named nonnegative-stock trigger exists and calls `private.enforce_nonnegative_stock_movement()`; the live function definition matches the file inspected. Do not replay the trigger replacement blindly. |

These checks show that the effects of the four files are already represented in the current schema, but they do not prove which earlier migration or manual operation created them.

## Duplicate applied migration name

Supabase contains both:
- `20261205194904_create_atomic_engineering_spare_part_request_link`
- `20261205195620_create_atomic_engineering_spare_part_request_link`

The repository has one file named `20261205200000_create_atomic_engineering_spare_part_request_link.sql`, whose version is not either applied version. Inspect the historical SQL and commit diffs before choosing a canonical source. Do not create a second copy or mark either version repaired without that review.

## Exact-name migrations already aligned

The current repository includes exact version/name files for the recent hardening migrations:
- `20261205221404_secure_manual_engineering_work_order_request_link`
- `20261205221523_enforce_manual_work_order_request_link_rls`
- `20261205222430_revoke_client_access_engineering_equipment_sync_nonces`
- `20261205222607_enforce_company_membership_for_stock_and_project_team_rpc`
- `20261205223230_route_legacy_engineering_request_rpc_through_secure_workflow`

## Safe operating rule

Until the historical SQL is recovered and the duplicate is explained:

1. Do not run `supabase db push` against production.
2. Do not run `supabase migration repair` or alter `schema_migrations`.
3. Do not rename old SQL files to match versions based only on timestamps or similar names.
4. Do not replay files whose schema effects already exist.
5. Keep production database changes additive, reviewed, and separately recorded.

This report is documentation only; it does not change the database or production application.


## Git history recovery check (follow-up)

The GitHub migration-directory commit history was inspected read-only (the available history returned 23 commits for this path). It confirms that several SQL sources with timestamp/name drift are present in repository history, including the commercial/finance removal, Returns/Lots/Suppliers removal, Engineering ID defaults, Engineering reference lists, company-scoped foreign-key migrations, negative-stock guard, and atomic Engineering request workflow.

This history review did **not** recover original SQL files for the 13 applied migration names listed above. The live schema can confirm current objects and behavior, but reconstructing SQL from current DDL would not prove the original migration statements, ordering, comments, grants, or intermediate data operations. Those 13 sources therefore remain unrecovered from the inspected repository history.

No database writes, migration-history edits, Auth configuration changes, or application deployment were performed during this follow-up.


### Duplicate atomic-request migration — additional evidence

The GitHub commit history contains two successive revisions of the same migration file:
- Commit `a19675dca7475d5ef8b0d897a9afb7dc654eba84` (19:49 UTC): initial `SECURITY INVOKER` implementation.
- Commit `0af50dcfaa80245df5ade8170261b2cf3c35554c` (19:56 UTC): strengthened company/module/scope validation and changed the canonical function to `SECURITY DEFINER`.

Their commit times closely correspond to the two Supabase history versions `20261205194904` and `20261205195620`. This is a strong likely explanation for the duplicate name, but the migration history API exposes version/name metadata rather than the exact SQL body, so it is not byte-for-byte proof of which body was applied under each version.

The live canonical function matches the later, strengthened implementation: `SECURITY DEFINER`, fixed empty `search_path`, authenticated execute allowed, anon execute denied. The legacy compatibility function is `SECURITY INVOKER`, also has a fixed empty `search_path`, and denies anon execution.

This reduces the duplicate-name concern: it appears to represent a deliberate two-step migration evolution rather than an unexplained repeated operation. Keep the current final SQL source; do not rewrite historical migration records.

### Branch-wide source recovery check — 2026-12-06

The repository's eight non-main branches were also checked by resolving each branch head and listing its tracked `supabase/migrations/` files. The check did not recover any of the 13 missing applied migration sources listed above. The feature branches retain copies of the four already-known migration files with version/name drift, but no additional original SQL for the missing baseline migrations was found.

This was a read-only branch/tree inspection. No branch was merged, no file was copied into `main`, and no migration history or database object was changed. The 13 original sources remain unrecovered; the safe operating rule above remains in force.

