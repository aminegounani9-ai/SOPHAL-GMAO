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
- Supabase reports 31 applied migration versions through `20261206064310_remove_duplicate_management_read_policies`; the current `main` branch contains 21 SQL files in `supabase/migrations`. The applied version/name inventory and repository filenames do not map one-to-one (including early foundation versions and later renamed/aligned files), so migration-history drift remains unresolved. The exact source SQL for every applied version and the disposition of every repository-only file must be reconciled before any database DDL. Do not apply the V2 SQL, run `db push`, repair versions, or edit `schema_migrations` while this discrepancy remains.
- Supabase's security inspection reports `private.employee_login_rate_limits` has RLS disabled. Do not auto-enable it without designing and reviewing the required policies; the security finding must remain visible until explicitly remediated.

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
