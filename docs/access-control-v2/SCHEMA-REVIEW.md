# Access Control V2 — pre-application schema review

**Status: not approved for production application.** Read-only review only; no SQL was applied.

## Production facts

- All eight V2 tables are absent from the production `public` schema.
- Required dependencies exist: `public.companies`, `public.effectif`, `auth.users`, and `private.has_company_access(_company_id uuid, _roles text[])`.
- `effectif.id` is the primary key, `company_id` is NOT NULL, and `matricule` is unique. The composite index `effectif_company_id_id_uidx` requested by the V2 SQL is not currently present; the V2 SQL creates it.
- Employee directory: 140 rows, 106 active. Every active employee has username, email, and matricule; active usernames are unique case-insensitively.
- The deployed `employee-login` Edge Function is active (v6, `verify_jwt=false` as expected for an unauthenticated login endpoint). It rate-limits through a service-role-only RPC, finds active employees by username, and signs in using Supabase Auth. It does not provision accounts or enforce a first-login password change.
- `employee-suggest` v2 returns HTTP 410. No employee-provisioning Edge Function is deployed.
- The private login-rate-limit table has RLS disabled, but only `service_role` has table privileges and only `service_role` can execute the rate-limit RPC; browser roles have no access.

## SQL package characteristics

`supabase/access-control-v2.sql` contains eight `CREATE TABLE IF NOT EXISTS` statements and sixteen policies. It contains no `DROP TABLE`, `DROP COLUMN`, `DELETE`, or data `UPDATE` statements. It does drop/recreate its own named policies. It is additive, but additive does not mean ready to apply: its security semantics and provisioning dependencies need review.

## Design items to close before application

1. **Audit log authenticity.** The `access_audit_logs` INSERT policy allows an authenticated user to create a self-attributed row. For trustworthy audit history, prefer a server-side service-role function or tightly controlled database trigger; do not let the browser author arbitrary audit events.
2. **Override history.** `UNIQUE(company_id,user_id,module_key,action_key)` allows only one override row per action, even after `expires_at`. This conflicts with retaining a history of repeated overrides. Decide on append-only history plus a partial unique index for active overrides.
3. **Duplicate active roles.** `access_user_roles` currently has no uniqueness rule preventing duplicate active assignments of the same role to a user. Add a partial unique index or define a deliberate multi-assignment rule.
4. **Generic scope references.** `access_user_assignments.assignment_id` has no FK to the target table because `assignment_type` is polymorphic. Server-side validation must verify the target exists, is active, and belongs to the same company for every supported type.
5. **Primary assignment consistency.** Multiple rows can be marked `is_primary=true` for the same user and assignment type. Define and enforce the intended uniqueness rule.
6. **Employee account state.** Add consistency constraints for statuses such as `active` requiring a valid `user_id`, and define safe transitions for provisioning, suspension, departure, and reset.
7. **Provisioning and password change.** Build server-side provisioning/deactivation/reset and first-login password-change enforcement before switching UI reads to V2. The current `employee-login` function does not inspect `must_change_password`.
8. **Role administration delegation.** Current role-catalog policies grant administration only to company `owner`/`admin`. Confirm whether the intended SOPHAL roles (Direction, Responsable Maintenance, Responsable Magasin, etc.) should administer selected permissions without receiving full company-admin access.
9. **Audit append-only model.** No UPDATE/DELETE policy is present, which is good. Ensure table grants/RLS and server-side insert paths preserve that invariant and do not allow forged records.
10. **Timestamps and seeds.** Define updated-at handling and deterministic default role/permission seeds; the current SQL creates the schema but does not provision roles or permission rows.

## Security preflight findings

- 65/65 public tables have RLS enabled.
- 214 public RLS policies target authenticated only; zero target anon/public.
- Existing public tables grant no TRUNCATE privilege to anon/authenticated.
- The default ACL for `supabase_admin` still grants TRUNCATE to anon/authenticated on future public tables it creates. This is a separate, unresolved security issue; no change was attempted.

## Decision

Do not apply the V2 SQL or wire the Administration UI to these tables until the migration provenance report is closed, the design items above are resolved, and the server-side provisioning/password-change path is implemented and tested.

### Auth-account readiness check

The production Auth directory currently contains one user total. A case-insensitive email join found **0/106 active Effectif employees** with a matching Auth user; all 106 are currently unprovisioned from the Auth perspective. Since `employee-login` looks up the employee's Effectif email and then calls `signInWithPassword`, the endpoint cannot authenticate an Effectif employee until a trusted provisioning flow creates the corresponding Auth account. Do not create these accounts from the browser or from a SQL script. Provisioning must be an approved server-side operation with a one-time temporary credential, forced first-login password change, rate limits, and an audit trail.
