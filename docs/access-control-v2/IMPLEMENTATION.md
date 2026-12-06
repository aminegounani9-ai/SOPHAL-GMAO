# SOPHAL GMAO — Access Control V2

## Scope
A new access-control layer for SOPHAL SPA, company id `496c6d2b-df22-4859-af96-48196b0a39c3`, backed by the existing employee register.

## Verified production inventory (read-only audit, 2026-12-06)
- `effectif`: 140 employees; 106 active and 34 inactive. Its columns include `id`, `company_id`, `matricule`, `nom`, `prenom`, `actif`, `username`, `telephone`, and `email`. `matricule` is unique.
- Earlier audit confirmed all 106 active employees have an email address and matricule. No employee records were changed.
- `effectif_unites`: 241 existing unit assignments.
- Legacy access data: `company_members` 18 rows, `user_module_permissions` 210 rows, `user_scope_assignments` 66 rows, and `warehouse_user_access` 12 rows.
- The existing helper signature is `private.has_company_access(_company_id uuid, _roles text[])`, SECURITY DEFINER.
- The existing audit table is `platform_audit_logs`; the new V2 audit table is separately named `access_audit_logs`. Do not confuse the two.
- Production has 31 applied migration records and `main` has 21 SQL files. Exact source recovery is now complete: all 31 production SQL payloads are preserved (6 byte-for-byte current-source matches plus 25 exact archived SQL files). Eleven current files are content-equivalent to applied versions despite filename/formatting drift; fourteen applied versions are archive-only. Three other current files have effects already present in production without a ledger version, and one commercial/finance removal file is untracked and incompatible with the current catalog. Provenance is not fully closed; see `docs/migration-reconciliation/PRODUCTION-RECONCILIATION.md`. Do not run `db push`, migration repair, edit `schema_migrations`, or apply the V2 SQL until the remaining provenance gaps and V2 schema review are signed off.
- `private.employee_login_rate_limits` has RLS disabled, but it is in the private schema and grants table access only to `service_role`; `anon` and `authenticated` have no table privileges, and only `service_role` can execute `public.consume_employee_login_attempt(text)`. Do not enable RLS blindly; retain the reviewed service-role-only boundary.

## Target model
- One employee identity is anchored to `effectif.id` and the unique employee `matricule`. The V2 employee-account relation uses a company-scoped composite FK to prevent cross-company employee linking.
- Login account identity remains Supabase Auth `auth.users.id`; never create passwords in SQL or store plaintext credentials.
- Username is generated from first name + surname, disambiguated with matricule where necessary.
- The matricule is a one-time temporary password only. Provisioning must happen in a trusted server-side Edge Function using Supabase Admin Auth; force password change at first login. Never expose service-role keys to the browser, and never store the temporary password in application tables or logs.
- 34 inactive employees remain in HR records and must not be provisioned.
- Roles are reusable templates; user-role assignments can be time-bound and multiple roles can be combined only through a documented conflict/precedence rule.
- Scope assignments support site, management, department, service, unit, team, warehouse and equipment.
- `access_user_assignment_permissions` preserves action permissions attached to each scope; `access_user_permission_overrides` is reserved for exceptional user-level overrides and requires a reason and optional expiry.
- Audit history is append-only for authenticated application users (no UPDATE/DELETE policies).

## Deterministic legacy mapping
1. `company_members` → base identity/membership link and initial legacy role mapping; retain original role text in the migration reconciliation output.
2. `user_module_permissions` → role or user permission grants by `module_key` and each true action column. False values must not accidentally become grants.
3. `user_scope_assignments` → `access_user_assignments`; map each row's `scope_type` / `scope_id` and preserve `job_title`. Copy action booleans to `access_user_assignment_permissions` using a legacy module key such as `legacy_scope`; map the `projects_can_*` columns separately to module `projects`.
4. `warehouse_user_access` → warehouse assignment plus scoped `stock.view` and `stock.issue` permissions from `can_view` / `can_issue`.
5. `effectif_unites` → reference for validating employee/unit assignments; do not create duplicate employee rows.
6. Compare source/target counts, distinct user counts, distinct scope counts, action totals, and deterministic row hashes. Keep source tables read-only until every module and direct API/RLS test passes.

## New additive schema
See `supabase/access-control-v2.sql`. It creates new tables only and intentionally does not drop, rename, truncate, or rewrite legacy tables. Assignment permission rows use a composite `(company_id, assignment_id)` foreign key so a permission row cannot point to an assignment belonging to another company.

## Migration / cutover sequence
1. Compare every migration file in GitHub with the applied versions returned by Supabase; resolve missing/extra/duplicate versions before DDL. Do not use `db push`, migration repair, or edit `schema_migrations` while drift is unresolved.
2. Review all RLS policies, helper functions, grants, and cross-company constraints in the proposed SQL. Apply additive schema only in a controlled migration after this review.
3. Copy legacy permission, scope, and warehouse access records into V2 with counts and deterministic reconciliation reports.
4. Add server-side employee provisioning, deactivation, and reset functions; test with a dedicated test account, not real employees.
5. Build the new Administration & Security UI and test each role and scope against direct API access.
6. Switch navigation and authorization reads to V2 behind a feature flag.
7. Validate all modules (Engineering + Stock) and confirm zero access regressions.
8. Only then retire legacy UI. Keep legacy tables read-only for a retention window; drop them only after dependency scans and signed-off reconciliation.

## Default principle
Deny by default. A user sees only explicitly granted modules and rows within their assigned scope. Hiding a menu item is not authorization; database RLS and server-side checks remain mandatory.


## Updated production preflight — 2026-12-06

- Public schema: 65/65 tables have RLS enabled; 214 policies target authenticated only; zero policies target anon/public. Existing public tables grant no TRUNCATE privilege to anon/authenticated. The default ACL for `supabase_admin` still grants TRUNCATE on future public tables it creates; see the migration reconciliation report.
- Employee directory: 140 rows total, 106 active. All 106 active employees have username, email and matricule; active usernames are unique case-insensitively.
- Deployed Edge Functions: `employee-login` v6 is active with `verify_jwt=false` (expected for login). It uses service-role rate limiting, looks up an active employee by username and signs in through Supabase Auth. It does not provision Auth users and does not enforce `must_change_password`. `employee-suggest` v2 responds HTTP 410. No employee-provisioning Edge Function is deployed.
- The V2 SQL package is still unapplied: all eight V2 tables are absent from public production schema. The SQL package is additive (8 tables, 16 policies; no DROP TABLE/COLUMN or data DML), but design review is still required before applying.
- See `SCHEMA-REVIEW.md` for outstanding schema/API design items. Do not wire the UI to V2 tables until the migration provenance and schema review are closed.

### Auth provisioning status

A read-only aggregate comparison found **1 Auth user total** and **0 of 106 active Effectif employees** with a matching Auth user email. The current `employee-login` function therefore has no provisioned active employee accounts to authenticate today; it will reject employee logins until server-side provisioning is implemented. No Auth users were created or modified during this audit.
