# SOPHAL-GMAO — Documentation

This repository is the new integration workspace for the SOPHAL maintenance and stock-management platform.

## Scope and guardrails
- Bring Engineering and Gestion Stock Pro into one coherent user experience.
- Preserve the existing applications and their data sources during assessment and foundation.
- Keep the two existing Supabase projects separate unless a later approved migration changes this decision.
- Never commit production data, credentials, access tokens, password hashes or service-role keys.
- Do not run schema changes, data migrations, policy changes or production deployments in this documentation phase.

## Documents
1. [Architecture](architecture.md) — target architecture and deployment considerations.
2. [Data mapping](data-mapping.md) — source-of-truth ownership and cross-system identifiers.
3. [Verified schema baseline](schema-baseline.md) — live columns, relationships and mapping constraints.
4. [Audit progress](audit-progress.md) — read-only security and integration audit status.
5. [Security plan](security-plan.md) — security workstreams and verification criteria.
6. [Module inventory](module-inventory.md) — complete functional scope.
7. [Implementation roadmap](roadmap.md) — staged delivery plan and exit criteria.
8. [Architecture decisions](decisions.md) — decisions and constraints.

## Status
Phase 1 — documentation and architecture foundation. No production system has been modified by this phase.
