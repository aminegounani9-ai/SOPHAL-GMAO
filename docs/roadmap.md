# Implementation Roadmap

## Phase 1 — Foundation and verification
**Status:** documentation branch created; this phase is in progress.
- Record target architecture and source-of-truth boundaries.
- Inventory all modules and integration touchpoints.
- Confirm repository and environment ownership.
- Perform read-only schema, policy, function and dependency audits.
- Produce detailed data dictionary and mapping.
- Record security findings in an appropriately restricted location.

**Exit criteria:** reviewed architecture, complete module inventory, schema evidence, security backlog and approved implementation sequence.

## Phase 2 — Security and identity design
- Define canonical identity mapping.
- Specify SSO claims, token lifecycle, nonce and replay handling.
- Define role and scope resolution.
- Design company/site/unit/warehouse isolation.
- Prepare test cases and rollback plans.
- Validate current SSO implementation before reuse.

**Exit criteria:** approved security design and passing non-production authorization tests.

## Phase 3 — Integration foundation
- Establish shared frontend shell and navigation.
- Define typed API contracts for each domain.
- Implement server-side session and permission validation.
- Add audit correlation IDs and integration observability.
- Establish development and staging environments.

**Exit criteria:** authenticated shell works without bypassing source-system authorization; CI checks pass.

## Phase 4 — Reference data integration
- Implement equipment cross-reference.
- Reconcile spare-part catalogue references.
- Implement idempotent synchronization and exception handling.
- Add monitoring and safe reprocessing.

**Exit criteria:** reconciliation reports are explainable; duplicates and conflicts are handled; no source data loss.

## Phase 5 — Functional integration
Integrate all Engineering and Stock Pro modules according to the complete inventory. Sequence workflows by operational dependencies, not by deleting or omitting modules.

**Exit criteria:** module-by-module acceptance tests, permission tests and user validation completed.

## Phase 6 — Production readiness
- Verify hosting runtime and persistent storage.
- Complete load, backup/restore and recovery tests.
- Complete security review and release checklist.
- Prepare monitoring, support and rollback procedures.
- Obtain explicit production release approval.

**Exit criteria:** signed operational acceptance and tested rollback.

## Change control
Every database migration, production policy change, data synchronization activation, SSO activation and deployment must have documented purpose and impact, recovery point, reviewed implementation, non-production test evidence, explicit approval, and post-change verification with rollback instructions.

## Current restriction
Until the relevant phase is approved, the original repositories and both existing Supabase projects remain unchanged. This roadmap commit changes documentation in the new repository only.
