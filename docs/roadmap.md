# Implementation Roadmap

## Phase 1 — Foundation and verification
**Status: completed in the unified repository.**
- Recorded target architecture and source-of-truth boundaries.
- Published the functional module inventory and integration touchpoints.
- Confirmed repository and environment ownership.
- Completed read-only schema, policy, function and dependency audits.
- Added data mapping, security plan and compatibility assessment.
- Established the unified React/Vite shell, Cloudflare Worker configuration and read-only API contract.
- Configured GitHub Actions to validate pushes to `main`.

**Exit evidence:** architecture and module inventory are present; the Worker foundation exposes read-only health/status routes; GitHub Actions typecheck and build steps passed.

## Phase 2 — Preserve and mount source applications
- Import source UI, assets and dependencies into isolated workspaces/packages without changing source behavior.
- Establish shared design tokens, route boundaries and error boundaries.
- Keep each source app's auth/session and API adapter isolated.
- Add a parity checklist for every source module before replacing any original screen.
- Preserve the complete Stock Pro mobile warehouse scanning workflow.

**Exit criteria:** source modules compile in the unified repository without losing imported assets, styles, dependencies or existing capabilities.

## Phase 3 — Security and identity design
- Define canonical identity mapping.
- Specify SSO claims, token lifecycle, nonce and replay handling.
- Define role and scope resolution.
- Design company/site/unit/warehouse isolation.
- Prepare test cases and rollback plans.
- Validate current SSO implementation before reuse.

**Exit criteria:** approved security design and passing non-production authorization tests.

## Phase 4 — Engineering runtime migration
- Inventory every Express route, SQLite table, transaction and file dependency.
- Design durable data access and backup/restore before moving any write path.
- Port read-only routes first; then write routes behind explicit feature flags.
- Resolve Engineering security findings in a controlled, reviewed remediation project.
- Add negative authorization tests for anonymous, technician, supervisor and admin roles.

**Exit criteria:** API parity and authorization tests pass in non-production; no Engineering Production connection before P0 findings are closed and independently verified.

## Phase 5 — Stock Pro and reference-data integration
- Preserve company_id isolation and existing RLS policies.
- Reconcile equipment and spare-part catalogue references.
- Implement idempotent synchronization and exception handling.
- Add tests for cross-company access denial, role permissions, negative stock prevention and transaction atomicity.

**Exit criteria:** reconciliation reports are explainable; duplicates and conflicts are handled; no source data loss.

## Phase 6 — Functional integration
Integrate all Engineering and Stock Pro modules according to the complete inventory. Sequence workflows by operational dependencies, not by deleting or omitting modules.

**Exit criteria:** module-by-module acceptance tests, permission tests and user validation completed.

## Phase 7 — Production readiness
- Verify hosting runtime and persistent storage.
- Complete load, backup/restore and recovery tests.
- Complete security review and release checklist.
- Prepare monitoring, support and rollback procedures.
- Obtain explicit Production release approval.

**Exit criteria:** signed operational acceptance and tested rollback.

## Change control

Every database migration, Production policy change, data synchronization activation, SSO activation and deployment must have documented purpose and impact, recovery point, reviewed implementation, non-production test evidence, explicit approval, and post-change verification with rollback instructions.

## Current restriction

The source repositories and both existing Supabase projects remain unchanged. The unified repository foundation does not yet contain active real business modules or Production data connections.
