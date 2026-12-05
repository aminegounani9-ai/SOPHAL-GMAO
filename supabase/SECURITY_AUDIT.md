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
