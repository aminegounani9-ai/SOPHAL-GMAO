# Production validation checkpoint — 2026-12-06

## Scope

Read-only validation of the current SOPHAL GMAO production database and repository state. This checkpoint records observations only. It does not authorize or perform production changes.

## Repository and CI

- Current source branch: `main`.
- The current production Pages deployment is successful. The deployed frontend commit is an ancestor of `main`; the eight later commits contain only migration/security documentation, the applied-SQL archive, and deployed Edge Function source synchronization. No frontend source changes are present in that delta.
- GitHub Actions on the current main head completed successfully:
  - Verify run 569: dependency audit, TypeScript validation, production build — all steps successful.
  - Preview build run 701: TypeScript validation and production build — all steps successful.
- The workflows do not run browser tests or end-to-end tests. A successful Vite build is not proof of runtime UI behavior.
- The current workflow has no dedicated unit-test or browser-E2E step.

## Database structural integrity

Read-only production catalog checks:

- 178/178 foreign-key constraints are validated.
- 118/118 CHECK constraints are validated.
- 65/65 public tables have RLS enabled (previous preflight).
- 214 public policies target `authenticated`; no policy targets `anon` or `public` (previous preflight).
- Existing public tables grant no TRUNCATE privilege to `anon` or `authenticated` (previous preflight).

These checks establish structural validation, not complete business-rule correctness or tenant-isolation testing.

## Stock and request data sanity checks

The following aggregate checks returned no anomalies at the time of inspection:

- 42 products; zero duplicate SKU groups within a company.
- Zero stock movements with null/non-positive quantity.
- Zero unrecognized stock movement types.
- Zero spare-part requests with missing/blank status.
- Zero request items with null/non-positive requested quantity.
- Zero negative approved/issued quantities.
- Zero negative stock balances by company/product/warehouse, using the signed movement ledger.

These are point-in-time read-only checks. They do not replace workflow testing or reconciliation against physical stock.

## Security findings still requiring controlled remediation

1. **Default privileges for future tables:** the default ACL for objects created by `supabase_admin` in `public` still grants broad table privileges, including TRUNCATE, to `anon` and `authenticated`. Existing tables are currently protected, but future tables created under that owner can inherit unsafe defaults. Do not treat the existing-table check as closing this issue.
2. **Trigger-function EXECUTE grant:** `private.enforce_nonnegative_stock_movement()` is a SECURITY DEFINER trigger function with default EXECUTE privileges visible to `authenticated` at the function-privilege level. The `anon` role lacks USAGE on the `private` schema, and the function is trigger-only, so this is not evidence of a successful direct invocation. Nevertheless, revoke unnecessary EXECUTE grants from client roles as a reviewed hardening change.
3. **Security-definer search paths:** most reviewed SECURITY DEFINER functions pin an empty search path; two private membership helpers pin `pg_catalog, public, auth`. Their bodies and schema CREATE privileges should be re-reviewed before any search-path adjustment. No changes were made.
4. **Multi-tenant runtime test:** production currently contains one company. Database constraints and RLS are present, but isolation between two real company tenants cannot be demonstrated using this dataset without creating a separate test tenant and test users.

## Application and employee readiness

- The browser Supabase client reads only `VITE_SUPABASE_URL` and `VITE_SUPABASE_PUBLISHABLE_KEY`; source comments explicitly prohibit service-role/secret keys in the browser.
- The root app lazy-loads the unified Stock Pro application and Engineering entry points.
- Source inspection found the `moduleSoon` string only in translation dictionaries; it was not found as a rendered placeholder reference in the inspected application file. This is not a substitute for a visual module-by-module test.
- Production Auth currently has no matching Auth account for any of the 106 active Effectif employees. The deployed employee-login flow therefore cannot authenticate those employees until a trusted provisioning flow is implemented and approved.
- The employee directory contains 106 active employees: 5 marked `admin`, 1 `superviseur`, and 100 `technicien`; all have a username, email, and matricule, and active employee emails are unique. These HR role labels are not automatically trusted as application access roles.
- The company membership table contains 18 records (1 active `owner`, 17 inactive); all new employees must remain least-privilege and pending approval until module permissions and scopes are deliberately assigned.
- The live Auth project has only one user and none of the 106 active employee emails match an Auth user. The employee-login Edge Function is live, but there is no deployed provisioning Edge Function. The existing UI calls `create-team-user` and `update-team-user`, neither of which is deployed in production; the old source-reference implementation assumes an auth.users trigger that does not exist in the current catalog. Do not deploy that legacy source unchanged.
- Supabase's default SMTP is unsuitable for bulk production invitations: it restricts delivery to pre-authorized team addresses and has changeable rate limits. A verified custom SMTP provider is required before inviting all staff by email. No invitation emails or Auth users were created.
- The employee-provisioning, deactivation/reset, and forced first-login password-change path is not yet production-ready.
- Access Control V2 remains unapplied and must not be wired into the Administration UI until its documented design issues and server-side provisioning dependencies are resolved.

## Migration provenance blockers

The migration reconciliation checkpoint remains open. The user explicitly confirmed that none of the four SQL files below was manually executed in Supabase SQL Editor. This rules out that proposed manual execution path but does not identify the actual source of catalog effects observed for the first three files. Their provenance remains unknown; the fourth file remains unsafe to replay:

- `20261204_engineering_form_id_defaults.sql`
- `20261204_engineering_reference_lists.sql`
- `20261205153000_prevent_negative_stock_movements.sql`
- `20261204193000_remove_commercial_finance_modules.sql`

Do not replay these files, run `supabase db push`, repair the migration ledger, or change `supabase_migrations.schema_migrations` until their provenance is established from Supabase SQL Editor history, deployment records, or an authoritative backup. The destructive commercial/finance removal file is not safe to replay against the current catalog.

## Actions explicitly not performed

- No production SQL migration or DDL was executed.
- No table, row, policy, grant, function, Auth user, or Edge Function was changed.
- No migration ledger entry was inserted, updated, deleted, or repaired.
- No Edge Function was deployed.
- No employee invitation email or Auth user was created.
- No browser visual test or end-to-end workflow test was claimed.

## Validation decision

**Status: NOT FULLY VALIDATED — production rollout remains blocked.**

Repository CI and structural database checks are green. Full validation is blocked by unresolved migration provenance, employee Auth provisioning, Access Control V2 design/security work, default-privilege hardening, and missing browser/E2E plus two-tenant isolation tests. Close these items in a staged, backed-up, explicitly approved change plan before declaring production fully validated.
