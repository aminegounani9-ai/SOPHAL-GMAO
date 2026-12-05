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

## High-priority table privilege finding — requires controlled remediation

A read-only grant inventory found that `anon` and `authenticated` have table-level `TRUNCATE` privilege on 64 public base tables (the two other grant entries are views, where TRUNCATE is not applicable). RLS is enabled on the 64 base tables, but PostgreSQL TRUNCATE is not filtered by row-level security. This is a critical over-grant even though the inspected RLS policies exist.

The same client roles also have broad table-level INSERT/UPDATE/DELETE grants on these tables; those row operations remain subject to RLS. Do not assume RLS protects TRUNCATE.

Default ACL inspection also shows default table privileges granted to `anon` and `authenticated` by both `postgres` and `supabase_admin`, including TRUNCATE. A safe remediation must therefore address:
1. Existing public base tables: revoke TRUNCATE from `anon` and `authenticated`.
2. Future public tables: correct default privileges for both grantor roles so TRUNCATE is not re-granted.
3. Re-check app workflows and verify effective privileges after the change.

No privilege was changed during this audit. This is a broad security change; obtain explicit approval before applying it. Retain service-role/owner capabilities. Do not revoke all DML grants blindly; review actual app call paths and RLS policies first.
