# Security Plan

## 1. Security objectives
Protect employee, equipment, maintenance, stock, supplier and company data while integrating the two applications. Authorization must be enforced at trusted service and database boundaries, not only in the user interface.

## 2. Public repository rule
This repository is public. Never commit:
- Supabase service-role keys, access tokens, passwords or private keys.
- .env files or production configuration containing secrets.
- Password hashes, employee personal records or production exports.
- Detailed exploit instructions or unredacted vulnerability evidence.
- Private customer/company data, operational logs or database backups.

Use placeholders in examples and store real secrets only in encrypted environment configuration.

## 3. Priority workstreams

### P0 — Identity and data access
- Inventory grants and RLS policies for both projects.
- Trace every frontend and backend access path before changing permissions.
- Verify anonymous access is limited to explicitly public data.
- Ensure employee and authentication records expose only required fields.
- Review SECURITY DEFINER functions for authorization, search_path, input validation and minimum returned columns.
- Confirm the frontend cannot choose another user's identity or elevate its own role.
- Preserve legitimate login and recovery flows while tightening access.

**Rule:** no blanket REVOKE, policy replacement or function modification before dependency analysis and a tested rollback plan.

### P1 — Tenant and organizational isolation
- Enforce company boundaries.
- Enforce site, unit, service, department and warehouse scopes.
- Derive access scope from trusted membership and assignment records.
- Test cross-company and cross-warehouse access attempts.
- Validate authorization for reads, inserts, updates, deletes, exports and RPC calls.

### P1 — SSO and session security
- Verify token signature, issuer, audience, expiry and permitted clock skew.
- Enforce one-time nonce use and replay rejection.
- Validate account active status and identity mapping on every exchange.
- Use strict CORS allowlists for known application origins.
- Apply rate limits to login, token exchange and sensitive endpoints.
- Keep signing secrets server-side and rotate them through a documented process.

### P2 — Audit, monitoring and recovery
- Record security-sensitive actions and integration outcomes.
- Avoid logging passwords, tokens, secret values or unnecessary personal data.
- Alert on repeated authentication failures and authorization denials.
- Define backup, restore and incident-response procedures.
- Test rollback before production releases.

## 4. Minimum authorization test matrix

| Test | Expected result |
|---|---|
| Anonymous client reads protected operational data | Denied |
| User from Company A requests Company B records | Denied |
| User assigned to Unit 1 requests Unit 4 records without scope | Denied |
| Technician attempts an unassigned approval action | Denied |
| Viewer attempts a write operation | Denied |
| Client tampers with user/company/warehouse identifiers | Server ignores or rejects unauthorized scope |
| Expired or invalid SSO token | Rejected |
| Reused SSO nonce | Rejected |
| Inactive or unmapped identity | Rejected |
| Authorized user performs an allowed action | Allowed and audited |

## 5. Safe remediation process
1. Capture current schema, grants, policies and function definitions.
2. Map application dependencies and legitimate access paths.
3. Reproduce findings in a non-production environment.
4. Design least-privilege changes with explicit rollback SQL.
5. Test login, normal operations and denial cases.
6. Obtain system-owner approval.
7. Apply changes in a controlled maintenance window.
8. Verify behaviour and monitor after release.

## 6. Current phase boundary
This document defines the work plan only. No grants, RLS policies, functions, triggers, secrets, users or production data are changed by this commit.
