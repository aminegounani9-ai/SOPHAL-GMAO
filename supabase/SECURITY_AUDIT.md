# SOPHAL GMAO — Security audit snapshot

Audit target: Supabase project `hjuidamnavreywfguhww`.
Audit date: 2026-12-05.
Scope: read-only Supabase Security Advisor and PostgreSQL catalog inspection.

## Current findings

### Anonymous execution

The inspected public `SECURITY DEFINER` functions do not grant `EXECUTE` to `anon`. The 10 application RPCs below are executable by `authenticated` users and are reported by Supabase Advisor as warnings because they are privileged functions exposed through the public API schema.

- `approve_inventory_count(uuid, uuid)`
- `complete_engineering_pm(bigint, text, text, text, integer, text)`
- `create_engineering_linked_spare_part_request(...)`
- `create_spare_part_issue_request(...)`
- `list_company_users_with_names(uuid)`
- `list_spare_part_requester_scopes(uuid)`
- `list_spare_part_requesters(uuid)`
- `process_spare_part_request(uuid, uuid, text, text, jsonb)`
- `save_warehouse_configuration(uuid, uuid, uuid[], uuid[], uuid[])`
- `set_spare_part_physical_stock(uuid, uuid, uuid, uuid, numeric, text)`

All 10 inspected application RPCs use an empty fixed `search_path`. They were retained because the application needs privileged, controlled workflows; blindly revoking authenticated execution or converting them to invoker could break operations. Each should continue to be reviewed for explicit authentication, company membership, module permission, organizational scope, and object-level authorization.

Other public SECURITY DEFINER routines found in the catalog are not executable by either `anon` or `authenticated` in the inspected ACL state:
- `capture_platform_audit_change()` (trigger-oriented; configured search path `pg_catalog, public`)
- `consume_employee_login_attempt(text)` (service-role only; empty search path)
- `rls_auto_enable()` (internal; `pg_catalog` search path)

### Engineering nonce table

- `public.engineering_equipment_sync_nonces` has RLS enabled.
- Direct table privileges for `anon` and `authenticated` were revoked.
- Supabase Advisor still reports the no-policy informational finding. This is expected while client roles have no direct table access; do not add a broad policy merely to silence the advisory.

### Password security

Supabase Advisor still reports `Leaked Password Protection Disabled`. The setting remains unconfirmed as enabled. Activate it in Supabase Dashboard → Authentication → Settings → Password Security, then re-run the Security Advisor to verify the warning disappears. This audit did not modify Auth settings.

## Verification limits

- Catalog/ACL checks and Security Advisor inspection are not authenticated end-to-end tests.
- No production request, stock movement, inventory adjustment, PM completion, or other operational write was generated as a test.
- No operational rows were created, changed, or deleted during this audit.
- The presence of a SECURITY DEFINER warning is not, by itself, proof of an exploitable vulnerability; the corresponding authorization logic still needs code review and controlled testing.

## Safe follow-up

1. Enable leaked-password protection and verify the Advisor finding clears.
2. Review each authenticated RPC's authorization logic and frontend call sites before changing grants or execution mode.
3. Run read-only authenticated checks using an authorized account.
4. Test write workflows only in an isolated staging project or with separately approved test data.


## Cross-module data integrity audit (read-only)

Tables checked: `pannes`, `org_equipment`, `spare_part_requests`, `spare_part_request_items`, `products`, `stock_movements`, and `engineering_stock_work_order_links`.

Current row counts at audit time:
- Pannes: 1,000
- Shared equipment: 446
- Spare-part requests: 11
- Request lines: 11
- Products: 42
- Stock movements: 15
- Manual Engineering↔request links: 0

Integrity checks returned zero for:
- Pannes with a non-null equipment ID pointing to a missing or different-company equipment row.
- Request lines with a missing/different-company parent request.
- Request lines with a missing/different-company product.
- Stock movements with a missing/different-company product.
- Engineering links with a missing/different-company panne or request.
- Invalid request-line quantities (requested <= 0, approved < 0, issued < 0, issued > approved, or approved > requested).
- Invalid movement quantities/costs.

All inspected foreign-key constraints were validated. Composite company-scoped foreign keys protect equipment organization, pannes→equipment, requests→equipment/organization, request lines→request/product/warehouse, stock movements→product/warehouse/location, and Engineering link→panne/request. The Engineering link table also has a unique index enforcing one linked request per company.

### Historic request ↔ OT mapping exceptions — do not auto-repair

Ten requests contain a work-order reference:
- Five references currently match a panne number, but the request's equipment ID does not match the panne's equipment ID (one of these five requests has no equipment ID on the request).
- Five references do not match any current panne number.

These are historic inconsistencies, not safe candidates for automatic mapping. No backfill or link row was created. Resolve only with a verified source record / reviewed mapping and explicit approval.

The nine historical request-linked stock movements all point to an existing request in the same company, and the request status is consistent with an issued movement. Issued quantities match the ledger quantities for all nine. The one approved-but-not-issued request and one submitted request have no outgoing ledger movement, as expected.

Nine historic movements with `reference_type='spare_part_request'` have null `unit_cost`; the historical unit costs cannot be derived safely from current product prices. Keep this historical limitation visible; do not fabricate costs.

### Foreign-key redundancy

`engineering_stock_work_order_links` has both simple cascade foreign keys and composite company-scoped restrictive foreign keys to `pannes` and `spare_part_requests`. The composite constraints are validated and protect tenant consistency. The older simple cascade constraints are redundant and may create confusing delete semantics alongside the composite RESTRICT constraints. No constraint was dropped or changed; review separately before any cleanup.

## High-priority table privilege finding — partial remediation applied (2026-12-06)

A read-only preflight on 2026-12-06 confirmed 65 public base tables and table-level TRUNCATE privilege for both `anon` and `authenticated` on 64 of them. RLS does not constrain PostgreSQL TRUNCATE.

### Applied

Migration `20261205231752_revoke_public_truncate_client_roles` was applied to the target project:
- Applied Supabase migration version `20261205231752` (`revoke_public_truncate_client_roles`).
- Revoked TRUNCATE on all current tables in schema `public` from `anon` and `authenticated`.
- Revoked TRUNCATE from the default table privileges of role `postgres` in schema `public`.
- Post-apply verification: effective TRUNCATE privilege count is 0 for both `anon` and `authenticated` across all current public base tables; `postgres` default ACL no longer includes TRUNCATE.
- No data, table definitions, RLS policies, or row-level DML grants were changed.

### Remaining limitation — future tables created by supabase_admin

The default ACL catalog shows that `supabase_admin` also has default table privileges granting TRUNCATE to `anon` and `authenticated`. The migration executor is `postgres`, is not a superuser, and is not a member of `supabase_admin`; it therefore cannot alter that role's default privileges. This portion was deliberately not attempted.

An authorized `supabase_admin` session must run:

```sql
ALTER DEFAULT PRIVILEGES FOR ROLE supabase_admin IN SCHEMA public
REVOKE TRUNCATE ON TABLES FROM anon, authenticated;
```

Until that is done, future public tables created by `supabase_admin` may inherit the TRUNCATE grant. This is not a fully closed finding.

### Verification still required

Re-query effective TRUNCATE privileges for all public base tables and inspect both default ACLs after the remaining `supabase_admin` change. Do not revoke SELECT/INSERT/UPDATE/DELETE blindly; row-level operations remain governed by RLS and require separate workflow review.


## Stock ledger authorization review — 2026-12-06 (read-only)

The live `stock_movements` INSERT policy was compared with the actual frontend call site.

### Observed application path

`integrations/stock-pro/src/App.tsx` exposes a "Nouveau mouvement" action when `accessFor("stock").canCreate` is true. The form currently offers only:
- `opening`
- `adjustment_in`
- `adjustment_out`

The form submits a direct PostgREST INSERT into `public.stock_movements`. The browser-side select is a user-interface constraint, not a security boundary.

### Policy concern

The live permissive INSERT policy has specific branches for:
- `stock_transfer` / `transfer_out` with transfer permission and warehouse transfer scope.
- `sale`, `return_out`, `adjustment_out` with issue permission and warehouse issue scope.
- `purchase`, `return_in`, `transfer_in`, `opening`, `adjustment_in` with receive permission and warehouse receive scope.
- A further generic fallback: `stock:create` plus warehouse `create` scope, with no restriction on `movement_type`.
- A separate sales branch for `sale` movements with reports:create and company role checks.

Because the policy is permissive (OR-combined), the generic fallback can authorize movement types such as `purchase`, `sale`, `return_in`, `return_out`, `transfer_in`, or `transfer_out` for a user who has stock:create and warehouse:create, even when the corresponding receive/issue/transfer permission branch is not satisfied. The table CHECK constraint only limits the movement type to the known enum-like text values; it does not enforce the matching business permission.

The permission model stores `can_create`, `can_issue`, `can_receive`, and `can_transfer` independently, and the frontend's `accessFor` helper also evaluates them independently. Therefore this is a genuine mismatch between the policy fallback and the application's finer-grained permission model.

### Applied remediation — 2026-12-06

The user approved tightening the production policy and aligning the UI. Migration `20261205232712_restrict_stock_movement_insert_to_operation_permissions` was applied to the target Supabase project and recorded in the repository.

The generic fallback (`stock:create` + warehouse `create`) was removed. The remaining policy branches explicitly require:
- `transfer` permission and transfer warehouse scope for `stock_transfer / transfer_out`;
- `issue` permission and issue warehouse scope for `sale`, `return_out`, and `adjustment_out`;
- `receive` permission and receive warehouse scope for `purchase`, `return_in`, `transfer_in`, `opening`, and `adjustment_in`;
- the existing separate authorized sales branch for `sale / sale`.

The Stock Movements page now displays the manual movement action only when the user has receive or issue permission. Its form offers opening/inbound adjustment only with receive permission and outbound adjustment only with issue permission. The form remains a usability constraint; the database policy is authoritative.

Post-apply catalog verification confirmed the policy no longer contains the generic create fallback. No stock movements or other operational rows were inserted, updated, or deleted as part of this remediation.

### Remaining verification

- Run GitHub CI and the Cloudflare Pages build/deploy for the frontend change.
- Validate with real authorized receive-only, issue-only, and no-permission accounts in an isolated/staging environment. No production transaction test was performed.
- Continue the separate review of the sales branch and the remaining warehouse workflows without broadening the policy again.

## Follow-up RPC review — 2026-12-06 (read-only)

A second review checked the current definitions, execute grants, fixed search paths, and frontend call sites for the 10 authenticated application RPCs flagged by Supabase Security Advisor.

### Confirmed controls

- All 10 retain a fixed empty `search_path`.
- None grants `EXECUTE` to `anon`; authenticated execution is required by the application.
- The inventory approval RPC checks authentication, company membership, inventory approval permission, warehouse approval scope, draft state, and locks the count and relevant product rows before posting adjustments.
- The spare-part request creation and processing RPCs check authentication, company membership, module/scope permissions, request state, line quantities, product/company ownership, warehouse access, and stock availability before issuing ledger movements.
- The warehouse configuration RPC checks owner/admin membership and validates the warehouse, services, units, and selected active company users before replacing assignment rows.
- The physical stock adjustment RPC checks authentication, company membership, product/warehouse/location ownership, and the correct receive/issue permissions before writing a ledger movement.
- The company-user listing and requester-list RPCs restrict returned users to the caller's company and relevant scopes/relationships.

No grant changes or function rewrites were made during this review. The Advisor warnings remain because these are authenticated SECURITY DEFINER RPCs; the warning alone is not evidence of an exploitable path.

### PM completion technician provenance — follow-up required

The `complete_engineering_pm` RPC correctly checks authentication, active company membership, allowed company role, equipment scope for shift leaders/technicians, duplicate completion state, and chronological dates. However, `p_technicien` is accepted as caller-supplied text and is written to the completed PM record without server-side validation against the company's personnel register.

The frontend dropdown is populated from active `effectif` rows, but this is not a server-side security boundary. A direct RPC caller could submit an arbitrary technician label. This is a data-integrity/provenance weakness rather than a demonstrated privilege escalation.

Read-only comparison for the SOPHAL company found:
- 106 active personnel rows;
- no duplicate active full names;
- 4 currently planned PM rows with a non-empty responsible name, all matching an active personnel record;
- 1,331 historic completed PM rows with a non-empty technician label, of which 386 do not match a currently active personnel full name.

The historic mismatches may reflect former employees or legacy naming differences; they must not be rewritten or treated as invalid without source review. A safe future hardening should validate only new PM completions against active personnel, while preserving historic technician text. Before applying that change, confirm whether PM completion may legitimately be recorded by a supervisor for a technician who is no longer active or whose name differs from the personnel register.

### Current Security Advisor snapshot

As of 2026-12-06:
- 10 authenticated SECURITY DEFINER RPC warnings remain.
- 1 informational `RLS Enabled No Policy` finding remains for `engineering_equipment_sync_nonces`; this is expected because client-role table privileges were revoked and no client policy should be added just to silence the notice.
- 1 warning remains for disabled leaked-password protection; this requires the supported Supabase Auth dashboard setting and was not changed through SQL.



### PM technician validation — applied 2026-12-06

Approved hardening applied to production migration `20261206063600_validate_pm_technician_against_active_company_staff`:
- `complete_engineering_pm` now rejects an empty technician or a name that does not match an `effectif` row with the same `company_id` and `actif = true`.
- Matching is case-insensitive and normalizes repeated whitespace; the stored display label is trimmed.
- Existing authentication, active company membership, role, equipment-scope, duplicate-completion, and date validations remain in place.
- Only new PM completion calls are affected. No historical `pm_realisees` rows or personnel records were changed.
- Frontend no longer substitutes the current user's email or a generic label; a technician must be selected from the active staff dropdown before submission.
- Production verification confirmed the function still has fixed empty `search_path`, remains SECURITY DEFINER, is executable by authenticated users only (not anon), and includes the active-company-effectif check. Security Advisor still reports the expected authenticated SECURITY DEFINER warning; this change does not eliminate that category.
- No production PM completion transaction was created as a test. Authenticated end-to-end validation remains pending.


### Warehouse access RLS performance — applied 2026-12-06

- Supabase performance lint identified `auth.uid()` being evaluated from the `warehouse_user_access_self_or_admin_read` policy predicate.
- Applied migration `20261206080000_optimize_warehouse_user_access_rls_auth_initplan`: changed `auth.uid()` to `(SELECT auth.uid())` in the policy predicate.
- The policy still allows a user to read their own assignment rows and owners/admins to read company rows; no policy roles, write checks, membership rules, or table data changed.
- Post-apply verification confirmed the stored predicate uses the scalar subquery. The performance lint result no longer includes `auth_rls_initplan` for this policy.
- Other performance findings remain under review: duplicate indexes and multiple permissive policies. No indexes or access policies were removed as part of this pass because they need per-table constraint/dependency and behavior review.


### Duplicate management read policies — applied 2026-12-06

- Supabase performance lint identified duplicate permissive SELECT policies on `effectif_unites` and `engineering_stock_access`.
- Preflight confirmed each SELECT policy had the exact same predicate as its table's existing `ALL` policy for the same authenticated role.
- Migration `20261206064310_remove_duplicate_management_read_policies` removed only the two redundant SELECT policies. The corresponding `ALL` policies remain and continue to govern SELECT/INSERT/UPDATE/DELETE with unchanged company-role checks.
- Post-apply verification confirmed each table now has only its original `ALL` policy; no table rows, grants, or company-role rules were changed.
- Supabase performance lint's multiple-permissive-policy count decreased from 6 to 4. Remaining policies are intentionally distinct (scoped warehouse reads vs admin access; admin vs scoped project creation) and were not merged.


### Exact duplicate index cleanup — applied 2026-12-06

A catalog preflight compared index definitions at the PostgreSQL catalog level (access method, key columns, opclasses, collations, sort options, predicates, expressions, uniqueness and key/include column counts). It found 22 exact duplicate pairs across 16 tables.

Before removal, each candidate was checked for constraint ownership:
- For 14 company-scoped unique-index pairs, the retained `*_key` / `*_uniq` index was the one owned by the UNIQUE constraint and/or referenced by foreign-key constraints. The duplicate `ux_*` index had no constraint dependency.
- Seven duplicate single-column indexes on `spare_part_details` and one duplicate composite index on `spare_part_request_items` were non-constraint indexes with identical definitions.

Applied cleanup removed only the redundant, non-constraint copies:
- `ux_inventory_counts_company_id_id`
- `ux_org_departments_company_id_id`
- `ux_org_equipment_company_id_id`
- `ux_org_managements_company_id_id`
- `ux_org_services_company_id_id`
- `ux_org_sites_company_id_id`
- `ux_org_units_company_id_id`
- `ux_product_categories_company_id_id`
- `ux_products_company_id_id`
- `ux_project_tasks_company_project_id`
- `ux_projects_company_id_id`
- `ux_spare_part_requests_company_id_id`
- `ux_storage_locations_company_id_id`
- `ux_warehouses_company_id_id`
- `spare_part_details_department_id_idx`
- `spare_part_details_equipment_id_idx`
- `spare_part_details_storage_location_id_idx`
- `spare_part_details_service_id_idx`
- `spare_part_details_site_id_idx`
- `spare_part_details_unit_id_idx`
- `spare_part_details_warehouse_id_idx`
- `idx_spare_part_request_items_company_request`

Post-change verification returned zero remaining exact duplicate index pairs in the public schema. All constraint-owned indexes were retained. No table rows, constraints, RLS policies, grants, or application workflows were changed. Index storage reclaimed is approximately 0.4 MB based on pre-change catalog sizes.

The change was executed directly against the target database after preflight. It has not been added to Supabase migration history because the repository/production migration-history reconciliation remains unresolved; do not run `db push` or migration repair as a shortcut. The exact SQL above should be retained as an applied-change record and reconciled into the migration source history only after the baseline mismatch is resolved.


### Post-cleanup performance Advisor snapshot — 2026-12-06

After the duplicate-index cleanup, Supabase Performance Advisor reports:
- 35 unindexed foreign-key findings remain.
- 123 unused-index informational findings remain.
- 4 multiple-permissive-policy warnings remain (the same four distinct policy combinations previously reviewed).
- A fresh PostgreSQL catalog comparison reports zero exact duplicate index pairs in schema `public`.

The unindexed-FK findings were not auto-fixed. They require prioritization by table growth, query plans, write overhead, and the exact composite column order. Several affected tables are currently small or have low/unknown row estimates, and blindly adding every suggested index would increase write and storage costs. The unused-index findings were also not treated as a drop list: usage statistics may reset after restarts and indexes may support infrequent maintenance, FK enforcement, or future workflows. No further index changes were made in this pass.


### Foreign-key index review — PM history index applied 2026-12-06

Reviewed the remaining foreign-key index findings against table sizes, estimated live rows, existing index definitions, and observed scan counters.

One finding was prioritized:
- `public.pm_realisees(id_pm_prog)` references `pm_programmees(id)` with `ON DELETE CASCADE`.
- `pm_realisees` contains approximately 1,331 live rows and the relationship is used by PM history workflows.
- No valid index had `id_pm_prog` as its leading key column.

Applied directly to the target database:
```sql
CREATE INDEX IF NOT EXISTS pm_realisees_id_pm_prog_idx
ON public.pm_realisees USING btree (id_pm_prog);
```
Post-change verification confirmed the index exists, is valid and ready, and occupies approximately 48 kB. The catalog count of public foreign keys without a covering child-side index decreased from 35 to 34. No rows, foreign-key definitions, or application permissions were changed.

The other findings were not mass-indexed: most affected tables currently contain very few rows or are empty, and additional indexes would add write/storage overhead without demonstrated benefit. Revisit as those tables grow or query plans identify a bottleneck.

This was applied directly to the target database. Because production migration history reconciliation remains unresolved, it is documented here rather than added to the normal migrations directory or replayed through `db push`.


### PM completion insert path locked to the validated RPC — 2026-12-06

Preflight confirmed that `authenticated` had direct INSERT privilege on `public.pm_realisees` and the permissive `pm_realisees_insert_maintenance` policy allowed maintenance-role users to insert completion rows directly. That bypassed the active-effectif technician validation implemented in `public.complete_engineering_pm(...)`.

Applied directly to the target database:
```sql
REVOKE INSERT ON TABLE public.pm_realisees FROM anon, authenticated;
DROP POLICY IF EXISTS pm_realisees_insert_maintenance ON public.pm_realisees;
```

Post-change verification:
- `anon` INSERT privilege: false.
- `authenticated` INSERT privilege: false.
- `service_role` INSERT privilege: retained.
- RLS remains enabled.
- `complete_engineering_pm(bigint,text,text,text,integer,text)` remains owned by `postgres`, SECURITY DEFINER, and fixed to an empty `search_path`.
- RPC EXECUTE: authenticated true; anon false.
- Read, update and manager-delete policies were not changed.

The application already completes PM through this RPC; no frontend change was needed. No PM history rows were inserted, updated or deleted. No production transaction test was run.

This was applied directly to the target database and documented here. It was not added to the normal migration chain because production migration-history reconciliation remains unresolved; do not use `db push` or migration repair to replay it.


### Platform audit trigger search_path hardening — 2026-12-06

Reviewed `public.capture_platform_audit_change()`, a SECURITY DEFINER trigger function attached to 10 audit triggers. It used `search_path = pg_catalog, public`; all application objects in its body are already schema-qualified, and built-ins resolve from `pg_catalog`.

Applied a behavior-preserving hardening:
```sql
CREATE OR REPLACE FUNCTION public.capture_platform_audit_change()
-- same existing body; only function setting changed
SET search_path TO pg_catalog;
```

Verified after change:
- SECURITY DEFINER retained.
- `search_path=pg_catalog`.
- EXECUTE remains false for anon and authenticated.
- All 10 existing triggers remain attached.
- No table rows, trigger definitions, or application grants were changed.

Applied directly to the target database and recorded here. Not added to migration history while repository/database migration reconciliation remains unresolved.


### Cross-module direct-write and RLS review — 2026-12-06

Read-only review covered the Engineering UI write paths, Stock UI write paths, public-table RLS catalog, key tenant foreign keys, and current Supabase security/performance advisor output.

Verified:
- All 65 public base tables have RLS enabled; none are missing RLS.
- 219 public RLS policies were inspected; none target `anon` or `PUBLIC`.
- Tenant-composite foreign keys are present for key records including breakdowns, breakdown parts, planned/completed PM, operating time, machine-part compatibility, spare requests/items, stock movements, transfers and transfer items.
- Stock ledger has only scoped SELECT and INSERT policies; no direct UPDATE/DELETE policy was found.
- The frontend creates PM completions through `complete_engineering_pm`; it does not directly insert into `pm_realisees`. Direct INSERT was therefore revoked as documented above.
- Spare requests and request items have requester, draft-state, module, product/unit and warehouse checks.
- The 4 remaining multiple-permissive-policy performance findings were reviewed: the two warehouse assignment read overlaps preserve admin read plus scoped read; project INSERT overlaps split admin and manager cases. No policy was removed.
- Unused-index advisor findings were not treated as a deletion list; no index was dropped in this pass.

Items intentionally left unchanged pending a dedicated access-model review:
- Engineering direct-write policies for `pannes`, `panne_pieces`, `pm_programmees` and `operating_time` primarily gate by company role and do not consistently call the newer module/equipment-scope helpers. Tightening them without mapping every active user and UI workflow could block legitimate maintenance operations.
- Current `company_members` has 18 rows, but only 1 is active and 17 are inactive. Previous identity audit also found only 1 `user_id` matching an Auth user. No automatic user remapping or activation was performed.
- Because membership identity and equipment-scope mapping need reconciliation, no broad RLS policy or grant changes were made for these Engineering tables.

Advisor snapshot: 4 multiple-permissive-policy warnings and 34 unindexed foreign-key findings remain; 123 unused-index informational findings are not a safe removal instruction. Existing SECURITY DEFINER advisor findings remain individually reviewed; do not blindly convert or revoke privileged RPCs.

No operational rows were inserted, updated or deleted during this review. No stock movement, PM completion, or production transaction test was run.


### Auth identity reconciliation snapshot — 2026-12-06

A fresh read-only comparison against `auth.users` confirmed:
- `company_members`: 18 rows; 1 active, 17 inactive; 1 user ID matches Auth and 17 do not.
- `user_module_permissions`: 14 distinct user IDs; 0 currently match Auth.
- `user_scope_assignments`: 14 distinct user IDs; 0 currently match Auth.

These permission/scope rows may be legacy identifiers, but their intended owners cannot be inferred safely. No user IDs, roles, active flags, module permissions, or scope assignments were modified. Before any RLS tightening based on these tables, obtain an authoritative account-to-person mapping and review the proposed mapping with the company administrator.


### Detailed account-to-staff reconciliation — 2026-12-06

A further read-only audit compared the identity columns in `company_members`, `user_module_permissions`, `user_scope_assignments`, and `effectif` against `auth.users`, without returning personal email addresses or employee identifiers.

Latest counts:
- Company membership roles/status: 1 active owner with a matching Auth user; 17 inactive rows (3 admin, 1 owner, 1 shift_leader, 12 technician), none matching Auth.
- `user_module_permissions`: 210 rows across 14 distinct user IDs; 0 rows match an Auth user.
- `user_scope_assignments`: 66 rows across 14 distinct user IDs; 0 rows match an Auth user.
- No active company membership exists for any user ID in either permission/scope set (0 permission users and 0 scope users with an active membership).
- No direct foreign key from these three access tables to `auth.users` exists.
- `effectif` has 106 active staff records; exact normalized email-to-Auth-email and username-to-Auth-email matches both returned zero. This is not proof that the records belong to different people; it means no deterministic mapping is available using those fields.

RLS review confirms:
- `user_module_permissions` and `user_scope_assignments` are readable by the matching user or company owner/admin; writes are owner/admin-only.
- `company_members` self/admin/team visibility is policy-scoped; changes are restricted to owner/admin policies.
- The existing SECURITY DEFINER listing RPCs require authenticated company access and filter assignment output to active company members where applicable.

Decision: treat all 210 module-permission rows and 66 scope-assignment rows as unresolved legacy access configuration. Do not delete, reassign, activate, or recreate them based on names, employee numbers, usernames, or guessed email patterns. Obtain an approved mapping from the company administrator first, then validate each proposed Auth UUID and role/scope before a separately reviewed change. No production data or access configuration was modified in this pass.


### Engineering equipment-scope RLS hardening — 2026-12-06

Reviewed direct frontend writes in `src/EngineeringApp.tsx`:
- `pannes`: direct INSERT and UPDATE from the WO form.
- `panne_pieces`: direct INSERT and UPDATE for parts attached to a WO.
- `pm_programmees`: direct INSERT and UPDATE for PM planning.
- `operating_time`: direct UPSERT for daily operating hours.
- PM completion remains routed through the validated `complete_engineering_pm` RPC.

The previous write policies gated by company role only. Updated the INSERT/UPDATE/DELETE policies for these four tables to retain their original role allowlists and additionally require `private.can_access_equipment_tag(company_id, equipment_tag, permission)` for the corresponding create/edit/delete operation. For `panne_pieces`, INSERT and UPDATE additionally require a parent breakdown in the same company with the same equipment ID. Existing SELECT policies were deliberately left unchanged.

Post-change catalog verification confirmed all expected policies and their role/action definitions. The authenticated role retains EXECUTE on the private equipment-scope helper; anon does not. The helper preserves owner/admin company access and otherwise checks the user's equipment scope permission. The original UI uses the equipment tag fields that the policies validate.

Read-only integrity check:
- Unmatched equipment tags: pannes 0, operating_time 0, panne_pieces 0.
- PM planned rows with a machine_tag not matching a current org_equipment tag: 3.
- Existing panne_pieces parent/equipment mismatches: 0.

The three unmatched historic PM rows were not rewritten. Because their equipment identity cannot be safely inferred, updates to those rows may remain blocked until an administrator supplies the correct mapping. No historical rows were changed; observed table counts after the policy change were pannes 1,000, panne_pieces 1, PM programmees 1,356, and operating_time 2,598.

No authenticated transaction/E2E tests were run, and no production data was inserted, updated or deleted. The policy changes were applied directly to the target database. They are documented here but not added to the normal migration chain while GitHub/Supabase migration-history reconciliation remains unresolved; do not run `db push` or migration repair to replay them.


## Public-schema anonymous table access review — 2026-12-06

A catalog audit inspected all 67 public relations (base tables and views), their RLS state, view options, client-role grants, and anonymous policies.

### Findings

- All inspected public base tables have RLS enabled.
- The two public views, `machines` and `stock_balances`, both have `security_invoker=true`; they do not intentionally bypass underlying table RLS.
- No public-schema RLS policy targets `anon` or `PUBLIC`.
- Before remediation, the `anon` role had direct table-level privileges on public tables/views despite the absence of anonymous RLS policies. This was unnecessary exposure at the SQL privilege layer.
- The existing Engineering SELECT policies on `pannes`, `panne_pieces`, `pm_programmees`, and `operating_time` allow active company members to read company-wide records. They were not narrowed in this pass: the current Engineering frontend loads company-wide maintenance history to calculate reliability KPIs and company dashboards, and a scope-only SELECT policy without a redesigned aggregation path could silently undercount MTBF/MTTR, downtime, and PM completion. Equipment-scope write policies remain enforced separately.

### Applied least-privilege remediation

Executed directly against the target database:

```sql
REVOKE ALL PRIVILEGES ON ALL TABLES IN SCHEMA public FROM anon;
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
REVOKE ALL ON TABLES FROM anon;
```

Post-change verification across all 67 public relations confirmed effective `anon` privileges:
- SELECT: 0
- INSERT: 0
- UPDATE: 0
- DELETE: 0
- TRUNCATE: 0

The `postgres` default table ACL no longer grants privileges to `anon`. Authenticated grants, table definitions, RLS policies, views, and operational data were not changed. No production data was inserted, updated, or deleted.

### Remaining default-privilege limitation

The catalog still shows a separate `supabase_admin` default table ACL granting privileges to `anon` for future tables created by that role. The current migration executor cannot modify `supabase_admin` default privileges. An authorized `supabase_admin` session must run:

```sql
ALTER DEFAULT PRIVILEGES FOR ROLE supabase_admin IN SCHEMA public
REVOKE ALL ON TABLES FROM anon;
```

Re-check effective privileges after that change and whenever new public tables are introduced. No migration file was added because the GitHub/Supabase migration-history reconciliation remains unresolved; do not run `db push` or migration repair to replay direct database changes.

### Current Security Advisor snapshot

The latest Security Advisor still reports:
- 10 authenticated SECURITY DEFINER RPC warnings (reviewed previously; retained because authenticated workflows depend on them and each requires object-level authorization).
- 1 informational RLS-enabled/no-policy finding for `engineering_equipment_sync_nonces` (expected after direct client grants were revoked).
- 1 leaked-password-protection warning (Auth setting remains unconfirmed as enabled).

No production transaction tests were run.


### Additional client-role privilege minimization — 2026-12-06

A further ACL audit found that `authenticated` held table-level `TRIGGER`, `REFERENCES`, and `MAINTAIN` privileges on 66 of the 67 public relations. These are schema/maintenance capabilities and are not used by the browser application. Neither `anon` nor `authenticated` has `CREATE` on schema `public`.

Applied directly:

```sql
REVOKE TRIGGER, REFERENCES, MAINTAIN
ON ALL TABLES IN SCHEMA public FROM anon, authenticated;
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
REVOKE TRIGGER, REFERENCES, MAINTAIN
ON TABLES FROM anon, authenticated;
```

Post-change verification across 67 public relations:
- `authenticated`: SELECT 66, INSERT 65, UPDATE 66, DELETE 66; TRUNCATE 0, TRIGGER 0, REFERENCES 0, MAINTAIN 0.
- `anon`: SELECT 0, INSERT 0, UPDATE 0, DELETE 0, TRUNCATE 0, TRIGGER 0, REFERENCES 0, MAINTAIN 0.
- The two views are read-only for authenticated users; one relation has no direct INSERT grant, consistent with its relation type/purpose.
- The `postgres` default ACL has been narrowed. The separate `supabase_admin` default ACL still needs an authorized owner session to remove the same unnecessary future-table grants, alongside the anonymous grants listed above.

No RLS policies, application CRUD grants, operational rows, or table definitions were changed. No transaction tests were run.


## Spare-part reservation write-path hardening — 2026-12-06

A review of `integrations/stock-pro/src/SpareParts.tsx` confirmed the reservation UI uses only the `reserve_spare_part` and `update_spare_part_reservation` RPCs. The table also exposed direct authenticated INSERT and UPDATE policies, which allowed clients to bypass the RPC's available-stock check and to update reservation fields/status directly.

### Applied remediation

- Converted both reservation RPCs to `SECURITY DEFINER` with fixed empty `search_path`.
- `reserve_spare_part` now explicitly requires authenticated company membership, module create permission, warehouse create scope, an active same-company product, and product view scope. It retains the product row lock, computes on-hand and active reservations, rejects over-reservation, and records `created_by=auth.uid()`.
- `update_spare_part_reservation` now explicitly requires authenticated company membership, issue module permission, warehouse issue scope, and product view scope. It locks the reservation, permits only `issue` or `cancel` from the `reserved` state, and on issue locks the product and checks physical stock before writing the stock movement and changing status.
- Revoked direct authenticated INSERT/UPDATE/DELETE on `spare_part_reservations` and removed the corresponding INSERT/UPDATE RLS policies. The scoped SELECT policy remains.
- Revoked PUBLIC/anon EXECUTE on both RPCs and granted EXECUTE only to `authenticated`.

### Verification

- Before change, `spare_part_reservations` contained 0 rows; after change it still contains 0 rows. No operational reservation data was changed.
- Catalog verification confirms both RPCs are SECURITY DEFINER with `search_path=''`; anon EXECUTE=false and authenticated EXECUTE=true.
- Table privileges: authenticated SELECT=true, INSERT=false, UPDATE=false, DELETE=false; anon SELECT=false and INSERT=false.
- The only remaining reservation RLS policy is the scoped SELECT policy.
- Frontend code path reviewed: reservation creation/status changes call the two RPCs; no direct table INSERT/UPDATE call was found in the component.
- No production transaction/E2E tests were run. Do not treat catalog verification as an end-to-end workflow acceptance test.

These direct database changes are documented but not added to the migration chain because GitHub/Supabase migration-history reconciliation remains unresolved. Do not run `db push` or migration repair to replay them.


## Stock-transfer and notification workflow review — 2026-12-06

### Stock transfers

Reviewed the production schema, RLS policies, frontend flow in `integrations/stock-pro/src/StockOperations.tsx`, and the four transfer RPCs.

- Transfer creation uses `create_stock_transfer` (SECURITY INVOKER, fixed empty search_path, anon EXECUTE=false, authenticated EXECUTE=true). The function validates authenticated company access, distinct active same-company warehouses, non-empty lines, positive quantities, non-negative unit costs, and active same-company products. RLS additionally enforces transfer-module create permission and source/destination warehouse scope for both header and item rows.
- Approval, dispatch, and receipt use separate SECURITY INVOKER RPCs with fixed empty search_path and authenticated-only execution. Their table updates and stock movements remain subject to the existing RLS policies. Dispatch validates source warehouse transfer scope; receipt validates destination warehouse receive scope. Stock movement RLS requires the corresponding transfer/receive operation permission and warehouse scope.
- No direct frontend INSERT/UPDATE was found for transfer records; the UI calls the RPC workflow.
- The transfer header has no DELETE policy. The UI previously displayed a draft-delete action that could never succeed under RLS. Removed that misleading action rather than weakening the database policy or adding a new destructive capability.
- Current target counts: `stock_transfers=0`, `stock_transfer_items=0`. No operational transfer data was changed and no test transfer was created.

### Notifications

- Reviewed `notifications` RLS and frontend read/update flow. INSERT requires the authenticated actor to match `auth.uid()`, active company access, and entity-view authorization. SELECT/UPDATE/DELETE are restricted to the intended recipient, company access, and entity-view authorization.
- The frontend reads only the signed-in recipient's notifications and marks only their own notifications as read. Realtime inserts are filtered by company and then checked against the current recipient in the client.
- Current target count: `notifications=0`. No notification rows were inserted or modified.
- No notification policy changes were made because transfer notifications are written inside invoker RPCs and must continue to satisfy the existing actor/entity authorization checks.

### Remaining verification boundaries

- Catalog/function/RLS inspection only; no production transaction or end-to-end transfer/notification tests were run.
- The migration-history reconciliation remains unresolved. No migration repair, `db push`, or guessed migration replay was performed.


## Project task assignment membership guard — 2026-12-06

Reviewed `project_tasks.assigned_to`, `project_task_assignees.user_id`, and `project_team_members.user_id` against active `company_members`.

- Three existing `project_tasks.assigned_to` values do not match an active membership in the same company. They are legacy records; no user mapping was inferred and no task rows were changed.
- `project_team_members` already has a SECURITY DEFINER validation trigger checking the assigned user and assigning user are active members of the same company.
- `project_task_assignees` had no equivalent membership trigger and has no current rows.
- Added `private.validate_project_task_assignee_membership()` with fixed empty search_path. On new tasks and changed task assignees, it requires the assigned user to be an active member of the task company. For existing legacy task rows, an unchanged historical `assigned_to` value is allowed so unrelated task edits are not blocked. New/updated task-assignee rows require both the target user and assigning user to be active members of the same company.
- Attached BEFORE INSERT / UPDATE triggers to `project_tasks` and `project_task_assignees`.
- Revoked direct EXECUTE from PUBLIC, anon, and authenticated; the trigger owner retains execution. Verified anon/authenticated EXECUTE=false and fixed search_path.
- Verified triggers exist on both tables and row counts remain `project_tasks=5`, `project_team_members=0`, `project_task_assignees=0`. No operational data was inserted, updated, or deleted.
- No production transaction tests were run. No migration file was added because migration-history reconciliation remains unresolved; this direct target database change is documented here pending reconciliation.


## Active-member selection in project UI — 2026-12-06

- The company user-list RPC returns an `is_active` field, including inactive historical users for display and audit continuity.
- Project forms previously used the full member list for new task assignments, milestone/risk owners, issue assignees, RACI entries, change approvers, and project manager/responsible selection.
- Updated `ProjectManagement.tsx` and `ProjectManagementSuite.tsx` to use only `is_active=true` users in assignment selectors. Historical display/name resolution continues to use the full member list.
- This aligns the UI with the database membership-validation triggers and avoids offering inactive accounts for new assignments. No data changed.



### Machine-to-spare-part compatibility scope hardening — 2026-12-06

A review of `src/EngineeringApp.tsx` found that the machine compatibility form inserts directly into `public.machine_pieces`. The previous INSERT/UPDATE policies authorized maintenance roles at company level only, and DELETE authorized owner/admin/manager without checking equipment scope. The previous INSERT policy also did not explicitly verify that the selected part reference belonged to the same company.

Applied directly to the target Supabase project:
- Replaced the INSERT policy with a scoped policy requiring the original maintenance role allowlist, equipment `create` scope for the machine tag, an exact same-company match between `equipment_id` and `machine`, and a same-company `engineering_part_refs` row for `piece_id`.
- Replaced UPDATE with equivalent checks using equipment `edit` scope for both the existing and resulting row.
- Replaced DELETE with the original owner/admin/manager allowlist plus equipment `delete` scope.
- Kept the existing company-member SELECT policy unchanged.

Preflight and post-change integrity checks:
- `machine_pieces` contains 5 rows.
- 0 invalid equipment links, 0 machine-tag mismatches, and 0 part-reference/company mismatches.
- All 5 rows reference Engineering-source equipment.
- Post-change policy catalog inspection confirms the scoped INSERT/UPDATE/DELETE policies and unchanged SELECT policy.

No rows were inserted, updated, or deleted. No production transaction/E2E test was run. The change was applied directly because migration-history reconciliation remains unresolved; it is documented here but not added to the migration directory. Do not run `db push` or migration repair to replay it.



### PM history write-scope hardening — 2026-12-06

A catalog review found that `pm_realisees` had authenticated UPDATE and DELETE policies based on company role only. PM completion itself remains protected by the validated `complete_engineering_pm` RPC and direct INSERT is revoked, but the remaining direct UPDATE/DELETE policies did not enforce equipment scope.

Read-only preflight:
- `pm_realisees`: 1,331 rows.
- 3 historic rows have machine tags that do not resolve to current shared equipment; these same rows have null `equipment_id`.
- 0 equipment-ID mismatches among resolvable tags.
- 0 mismatches between the completion row and its parent `pm_programmees` company, machine tag, or equipment ID.
- The frontend loads PM history and completes PMs through the RPC; no direct UPDATE/DELETE call site was found in `src/EngineeringApp.tsx`.

Applied directly to the target Supabase project:
- Replaced UPDATE policy with the original maintenance-management role allowlist plus equipment `edit` scope.
- UPDATE now requires the row's equipment ID/tag to match a same-company `org_equipment` row and its `id_pm_prog` parent to match company, tag, and equipment ID.
- Replaced DELETE policy with the original owner/admin/manager allowlist plus equipment `delete` scope and the same equipment/parent consistency checks.
- Kept the company-member SELECT policy unchanged and kept direct INSERT revoked; new completion remains through `complete_engineering_pm`.

Post-change verification confirmed the new policies and unchanged data-integrity counts: 1,331 rows, 3 unresolved historic machine tags, 0 equipment-ID mismatches, and 0 parent mismatches. Those 3 legacy rows may remain blocked for UPDATE/DELETE until their equipment mapping is verified; no mapping was inferred and no history was rewritten.

No operational data was inserted, updated, or deleted. No authenticated transaction/E2E test was run. The changes were applied directly and documented here, not added to the migration directory while migration-history reconciliation remains unresolved. Do not run `db push` or migration repair to replay them.



### Spare-part request line direct-write hardening — 2026-12-06

A frontend call-site review of `integrations/stock-pro/src/SpareParts.tsx` confirmed that request creation and approval/rejection/issue actions use the controlled RPCs:
- `create_spare_part_issue_request`
- `create_engineering_linked_spare_part_request`
- `process_spare_part_request`

No direct request-line UPDATE or DELETE call site was found. The table's previous UPDATE policy allowed users with approve/issue request scope to directly change request-line quantities and other fields, bypassing the state transitions and stock-ledger logic in `process_spare_part_request`. Authenticated also held direct UPDATE and DELETE table privileges.

Applied directly to the target Supabase project:
- Dropped `spare_part_request_items_update_scoped`.
- Revoked direct UPDATE and DELETE table privileges from `anon` and `authenticated`.
- Kept scoped SELECT and the existing scoped INSERT policy for draft requests. Request creation continues through the SECURITY DEFINER RPCs; the INSERT policy remains limited to the caller's own draft request, active company permissions, product/unit assignment, and warehouse view scope.
- Confirmed the three RPCs remain SECURITY DEFINER, use fixed empty search_path, are executable by authenticated, and are not executable by anon.

Post-change verification:
- Policies remaining: scoped SELECT and scoped INSERT only.
- Authenticated privileges: SELECT=true, INSERT=true, UPDATE=false, DELETE=false.
- Anon UPDATE=false.
- Current request-line row count: 12; no rows were changed by this remediation.

No production request, approval, issue, or stock movement was generated as a test. No data was inserted, updated, or deleted. The direct database change is documented but not added to the migration directory while migration-history reconciliation remains unresolved; do not run `db push` or migration repair to replay it.



### Serialized-stock column privilege hardening — 2026-12-06

The serial-number UI in `integrations/stock-pro/src/SpareParts.tsx` inserts serial records on receipt and updates only the `status` column when the user changes a serial's state. The previous table-level UPDATE grant allowed an authenticated client with the relevant warehouse scope to change other fields as well, including product, warehouse, location, serial number, and received timestamp.

Applied directly to the target Supabase project:
- Revoked table-level UPDATE from PUBLIC, anon, and authenticated on `public.stock_serial_numbers`.
- Granted authenticated users column-level UPDATE on `status` only.
- Kept the existing scoped UPDATE RLS policy, which still requires lots/stock edit permission and warehouse edit scope.
- Kept INSERT and SELECT behavior unchanged.

Verification:
- Authenticated table-level UPDATE=false.
- Authenticated UPDATE(status)=true.
- Authenticated UPDATE(warehouse_id/product_id/serial_number)=false.
- Anon UPDATE(status)=false.
- The table currently contains no serial-number rows; no operational data changed.
- No production status-change transaction was generated as a test.

The current UI's status choices remain constrained by the existing database CHECK constraint (`in_stock`, `reserved`, `sold`, `returned`, `quarantine`, `scrapped`). This pass did not add business transition rules or connect serial status changes to stock movements; those semantics require a separate workflow design. No migration file was added while migration-history reconciliation remains unresolved.



### Inventory-count direct-update hardening — 2026-12-06

The inventory UI in `integrations/stock-pro/src/StockOperations.tsx` creates count drafts through `create_inventory_count_draft` and applies them only through `approve_inventory_count`. No direct UPDATE call site for `inventory_counts` or `inventory_count_items` was found. The previous direct UPDATE policies nevertheless allowed users with inventory/approval permission to modify counted quantities and count status outside the controlled approval RPC.

Preflight:
- `inventory_counts`: 0 rows.
- `inventory_count_items`: 0 rows.
- 0 non-draft counts and 0 orphan count items.
- `create_inventory_count_draft` remains SECURITY INVOKER with fixed empty search_path; authenticated execute true, anon false.
- `approve_inventory_count` remains SECURITY DEFINER with fixed empty search_path; authenticated execute true, anon false.

Applied directly to the target Supabase project:
- Dropped `inventory_counts_update_scoped` and `inventory_items_update_scoped`.
- Revoked table-level UPDATE from PUBLIC, anon, and authenticated on both tables.
- Kept scoped INSERT and SELECT policies. Draft creation remains supported; approval and stock adjustment remain exclusively through the validated `approve_inventory_count` RPC.
- No application UI call site depended on direct UPDATE.

Post-change verification:
- Authenticated INSERT remains true on both tables.
- Authenticated UPDATE is false on both tables.
- Remaining RLS policies are scoped INSERT and SELECT only.
- No rows were inserted, updated, or deleted.

No production inventory count or stock adjustment was created as a test. No migration file was added while migration-history reconciliation remains unresolved.

### Stock-transfer workflow review — 2026-12-06

Reviewed `integrations/stock-pro/src/StockOperations.tsx` and the four transfer RPCs:
- `create_stock_transfer`
- `approve_stock_transfer`
- `dispatch_stock_transfer`
- `receive_stock_transfer`

The UI creates transfers through the create RPC, and approval, dispatch, and receipt through their respective RPCs. No direct stock-transfer header/item UPDATE call site was found. All four functions are SECURITY INVOKER, use fixed empty search_path, are executable by authenticated, and not executable by anon. The dispatch/receive routines check source/destination warehouse permissions, transfer state, remaining quantities, and post corresponding stock movements.

Preflight integrity:
- 0 transfers, 0 transfer items, and 0 stock movements referencing stock transfers.
- 0 transfers without lines, 0 orphan transfer items, 0 invalid received quantities, and 0 same-warehouse transfers.

No stock-transfer schema or RLS changes were made in this pass. The current direct UPDATE policies on transfer headers/items remain a review item: because the RPCs are SECURITY INVOKER and use those UPDATE grants, removing direct writes safely requires a separately designed and reviewed RPC/trigger privilege model. Do not revoke those grants or change function security mode without that preflight and validation.



### SOP tenant-default hardening and project governance review — 2026-12-06

SOP table review:
- `src/EngineeringApp.tsx` passes the currently selected `companyId` explicitly in every SOP INSERT/UPDATE payload and scopes reads/writes by `company_id`.
- The database previously had a hard-coded `company_id` default pointing to one company. This could silently assign an SOP row to the wrong tenant if a future client omitted company_id.
- Preflight found 0 SOP rows. The `company_id` column is NOT NULL.
- Applied directly: `ALTER TABLE public.sop ALTER COLUMN company_id DROP DEFAULT`.
- Post-change verification: `company_id` remains NOT NULL and now has no default. Existing SOP RLS policies were left unchanged. No SOP data was present or changed.
- The application explicitly supplies company_id, so its current create/update path does not depend on the removed default.

Project governance review:
- `project_change_requests` and `project_documents` currently contain 0 rows.
- Project change request UPDATE is limited by RLS to users with project `approve` action; INSERT requires the authenticated requester and project `create` action; SELECT requires project access.
- Project documents INSERT requires uploader identity and project `create`; UPDATE requires project `edit`; DELETE requires project `delete`; SELECT requires project access.
- `ProjectManagementSuite.tsx` edits these records directly under the RLS policies. No direct schema/RLS changes were made to those workflows in this pass because approval-field/state-transition behavior needs a separately designed guard and no operational rows currently exist to validate legacy compatibility.
- Existing project assignment membership triggers and active-member selector filtering remain in place.

No operational data was inserted, updated, or deleted. No migration file was added because migration-history reconciliation remains unresolved. The direct SOP default change is documented here; do not run `db push` or migration repair to replay it.



### Project change-request approval integrity guard — 2026-12-06

Review found that the Project Management UI allowed a creator to choose an initial non-pending status and select any active member as `approved_by`. The INSERT RLS policy checked project-create permission, not project-approve permission, so a user who could create a change request could potentially insert it already marked approved. On updates, the UI could also submit a different approver identity.

Preflight:
- `project_change_requests` contains 0 rows.
- Existing UPDATE RLS remains restricted to `private.can_manage_project_action(company_id, project_id, 'approve')`.
- Existing INSERT RLS requires `requested_by=auth.uid()` and project-create action.
- The UI creates new requests as pending by default and has a status editor only for existing requests after this change.

Applied directly to target Supabase:
- Added private trigger function `private.guard_project_change_request_workflow()`, SECURITY INVOKER, fixed empty search_path; EXECUTE revoked from PUBLIC, anon, authenticated (trigger execution only).
- Added BEFORE INSERT OR UPDATE trigger on `project_change_requests`.
- Authenticated INSERT must be by the current requester and must start as `pending` with no approver/decision timestamp.
- Authenticated UPDATE cannot change company, project, requester, or request timestamp.
- On transition to `approved` or `rejected`, the database stamps `approved_by=auth.uid()` and `decision_at=clock_timestamp()`; the client cannot impersonate another approver.
- `implemented` is allowed only from `approved` and preserves the original approver and decision timestamp.
- `under_review` and non-final `pending` transitions clear approval metadata; final decisions cannot be reopened as pending or moved back to review.
- If status is unchanged, the trigger preserves existing approval identity/timestamp regardless of client payload.

Frontend update:
- `ProjectManagementSuite.tsx` no longer offers an arbitrary approver selector.
- New change requests cannot select an initial status; they start pending.
- Existing change requests expose status editing; approval identity and timestamp are supplied by the database trigger.

Post-change catalog verification:
- Trigger is present on `project_change_requests`.
- Function is SECURITY INVOKER, fixed empty search_path, anon/authenticated EXECUTE=false.
- Row count remains 0; no production request was created or modified.
- No production approval/rejection/implementation transaction or E2E test was run. Workflow behavior was verified by code and catalog review only.

This direct database change is documented but not added to the migration directory while migration-history reconciliation remains unresolved. Do not run `db push` or migration repair to replay it.
