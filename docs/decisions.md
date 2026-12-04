# Architecture Decision Log

## ADR-001 — Separate integration repository
**Status:** Accepted  
Create aminegounani9-ai/SOPHAL-GMAO as the integration workspace. Do not use either source repository as the integration workspace.

## ADR-002 — Preserve source repositories
**Status:** Accepted  
Engineering and Gestion Stock Pro remain intact during foundation and assessment. Integration work is developed in the new repository and later connected through reviewed branches, APIs or controlled code migration.

## ADR-003 — Keep Supabase projects separate initially
**Status:** Accepted  
Do not consolidate the two Supabase projects as part of initial integration. Each domain retains its existing data source until a separate approved architecture decision changes this boundary.

## ADR-004 — Full module scope
**Status:** Accepted  
The scope includes all modules from both applications. First-release sequencing may be staged, but modules are not silently discarded or hidden.

## ADR-005 — Security and data mapping before implementation
**Status:** Accepted  
Complete the security plan and architecture/data mapping before changing schemas, permissions, data or production workflows.

## ADR-006 — Public repository
**Status:** Accepted  
The repository remains public by user choice. Commits must contain documentation and source code suitable for public visibility only. No credentials, private operational data, unredacted security evidence or production exports may be committed.

## ADR-007 — No production mutation during foundation
**Status:** Accepted  
The foundation phase is read-only with respect to the original applications and Supabase projects. Any later write operation requires a separate implementation plan, explicit approval and verification.

## Open decisions
- Final unified frontend framework and repository structure.
- Whether the integration layer uses Cloudflare Workers, another Node-compatible runtime or a hybrid.
- Long-term Engineering persistence strategy.
- Canonical identity provider and SSO activation approach.
- Exact physical schema for cross-system identity and entity mappings.
- Deployment environments, domains and release ownership.

Open decisions must be supported by technical evidence and recorded here before implementation.
