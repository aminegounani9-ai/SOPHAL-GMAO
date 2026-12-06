# SOPHAL GMAO — Access Control V2

## Scope
A new access-control layer for SOPHAL SPA, company id `496c6d2b-df22-4859-af96-48196b0a39c3`, backed by the existing employee register.

## Verified source data
- `effectif`: 140 employees; 106 active, 34 inactive.
- `effectif_unites`: 241 existing unit assignments.
- Existing access records are present in `company_members`, `user_module_permissions`, `user_scope_assignments`, and `warehouse_user_access`.
- Existing RLS uses `private.has_company_access(...)`; the new layer reuses that existing authorization boundary.
- Production contains operational maintenance and stock history. No destructive changes are allowed.

## Target model
- One employee identity is anchored to `effectif.id` and the unique employee `matricule`.
- Login account identity remains Supabase Auth `auth.users.id`; never create passwords in SQL or store plaintext credentials.
- Username is generated from first name + surname, disambiguated with matricule where necessary.
- The matricule is a one-time temporary password only. Provisioning must happen in a trusted server-side Edge Function using Supabase Admin Auth; force password change at first login. Never expose service-role keys to the browser, and never store the temporary password in application tables or logs.
- 34 inactive employees remain in HR records and must not be provisioned.
- Roles are reusable templates; user-role assignments can be time-bound.
- Scope assignments support site, management, department, service, unit, team, warehouse and equipment.
- Per-user overrides require a reason and optional expiry.
- Audit history is append-only for authenticated application users (no UPDATE/DELETE policies).

## New additive schema
See `supabase/access-control-v2.sql`. It creates new tables only and intentionally does not drop, rename, truncate, or rewrite legacy tables.

## Migration / cutover sequence
1. Reconcile Supabase migration history before applying DDL. Do not use `db push`, migration repair, or edit `schema_migrations` while history drift is unresolved.
2. Apply additive schema in a controlled migration and run RLS/security advisors.
3. Copy legacy permission, scope, and warehouse access records into V2 with counts and deterministic reconciliation reports.
4. Add server-side employee provisioning function; test with a dedicated test account, not real employees.
5. Build the new Administration & Security UI and test each role and scope against direct API access.
6. Switch navigation and authorization reads to V2 behind a feature flag.
7. Validate all modules (Engineering + Stock) and confirm zero access regressions.
8. Only then retire legacy UI. Keep legacy tables read-only for a retention window; drop them only after dependency scans and signed-off reconciliation.

## Default principle
Deny by default. A user sees only explicitly granted modules and rows within their assigned scope. Hiding a menu item is not authorization; database RLS and server-side checks remain mandatory.
