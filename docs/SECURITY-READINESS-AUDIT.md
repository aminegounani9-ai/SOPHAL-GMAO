# SOPHAL GMAO — read-only Supabase security readiness audit

**Audit date:** 2026-12-04  
**Scope:** Existing Engineering and Gestion Stock Pro Supabase projects  
**Mode:** Read-only metadata, schema and security-advisor inspection

No SQL was changed. No RLS policy, grant, function, view, Auth setting, record or migration was modified. No production data was imported or written.

## Executive result

Neither source database is approved for a new SOPHAL GMAO integration connection yet. The audit surfaced security findings that must be reviewed and remediated in the source systems under a separately approved change plan.

### Engineering project

- Supabase security checks report **2 critical SECURITY DEFINER views**.
- Security checks report **6 SECURITY DEFINER functions** executable by roles that include unauthenticated and/or authenticated callers.
- Read-only policy inspection found permissive anonymous/public policies across core operational tables. These include broad read/write capabilities and must be replaced with a verified least-privilege access model.
- The employee table contains authentication-related password-hash fields. These must not be exposed through general employee read paths or copied into a new identity store.
- Security checks also report mutable function search paths and disabled leaked-password protection.
- The source legacy API's custom session model and SQL.js cache are not suitable as the new production trust boundary.

### Gestion Stock Pro project

- Supabase security checks report **63 affected resources** under the Anonymous Access Policies finding. The corresponding policies must be reviewed individually to distinguish intentional public access from unintended anonymous access.
- Security checks report **10 SECURITY DEFINER functions** callable by authenticated users. Each function needs an explicit authorization review, ownership check and privilege audit.
- Security checks report **3 RLS-enabled tables without policies**. Their schemas and exposure status must be reviewed before deciding whether policies are required.
- Leaked-password protection is disabled and should be included in the Auth hardening plan.

### Shared release gates

1. Review every exposed view and privileged function, including grants, search_path, caller authorization and SECURITY INVOKER suitability.
2. Replace broad anonymous/public access with explicit authenticated role and company/warehouse/unit ownership predicates.
3. Add negative authorization tests: anonymous, wrong company, wrong role, wrong unit, and cross-tenant references.
4. Validate all write paths and transactional RPCs for ownership, idempotency, and audit logging.
5. Re-run Supabase security checks and verify the findings are closed or explicitly accepted with documented rationale.
6. Only then connect the non-production integration environment; Production remains blocked until separate approval.

## Decision

- Engineering Production connection: **BLOCKED**
- Stock Pro Production connection: **BLOCKED pending policy/function review**
- Cross-system sync: **BLOCKED**
- Source database changes: **NOT PERFORMED**
- Production deployments: **NOT PERFORMED**

The detailed route-by-route Engineering API migration checklist is in docs/ENGINEERING-API-INVENTORY.md. Keep the two source projects independent while the security remediation and test plan are completed.
