# SOPHAL GMAO — Documentation

This repository is the unified development workspace for the SOPHAL maintenance and stock-management platform.

## Scope and guardrails

- Bring Engineering and Gestion Stock Pro into one coherent user experience.
- Preserve the original applications and their data sources during integration.
- Keep the two existing Supabase projects separate unless a later approved migration changes this decision.
- Never commit Production data, credentials, access tokens, password hashes or service-role keys.
- Do not run schema changes, data migrations, policy changes or Production deployments without explicit approval.
- All repository development is performed directly on `main`; no new feature branches are used.

## Documents

1. [Architecture](architecture.md) — target architecture and deployment considerations.
2. [Data mapping](data-mapping.md) — source-of-truth ownership and cross-system identifiers.
3. [Verified schema baseline](schema-baseline.md) — live columns, relationships and mapping constraints.
4. [Audit progress](audit-progress.md) — read-only security and integration audit status.
5. [Security plan](security-plan.md) — security workstreams and verification criteria.
6. [Module inventory](module-inventory.md) — complete functional scope.
7. [Implementation roadmap](roadmap.md) — staged delivery plan and exit criteria.
8. [Architecture decisions](decisions.md) — decisions and constraints.
9. [API foundation](api-foundation.md) — current read-only Worker routes and activation gates.
10. [Source compatibility](source-compatibility-assessment.md) — source application migration constraints.

## Current status

The architecture, module inventory, Cloudflare preview shell, CI workflow and read-only versioned API foundation are present on `main`. Typecheck and production build steps have passed in GitHub Actions. The real Engineering and Stock Pro modules are not yet imported or connected, and no Production database or Cloudflare deployment has been changed by this work.
