# SOPHAL GMAO — Unified platform roadmap and release gates

## Product objective

Deliver **one SOPHAL GMAO application with one shared operational data model**. Maintenance Engineering and Gestion Stock Pro are modules of the same product, not separate applications embedded in one shell and not two writable databases synchronized by background copying.

The target architecture and detailed workflows are specified in `docs/UNIFIED-PLATFORM-ARCHITECTURE.md`.

## Current implementation status (truthful)

- PR #1, #2 and #3 were merged into `main`; PR #4 API changes were transferred directly to `main` and the superseded PR was closed.
- The unified shell and read-only Cloudflare Worker API foundation are on `main`.
- Stock Pro source code, styles, assets, supporting libraries, Edge Function source and migration references are imported.
- Engineering frontend source, styles, i18n, assets and its legacy backend reference are imported.
- **The current shell still mounts Stock Pro as a nested React application.** It has a separate login/session and styling path. This is not the desired final unified experience.
- Engineering currently has a placeholder module catalogue; its legacy Express + SQL.js backend is not active.
- Stock Pro requires explicit `VITE_SUPABASE_URL` and `VITE_SUPABASE_PUBLISHABLE_KEY`; no Production connection is configured.
- The current Cloudflare Worker API is read-only. No cross-module operational writes or synchronization are enabled.
- A 29-endpoint Engineering API inventory is documented in `docs/ENGINEERING-API-INVENTORY.md`.
- A read-only Supabase security readiness audit is documented in `docs/SECURITY-READINESS-AUDIT.md`. Production connections remain blocked pending remediation and negative authorization tests.
- Stock Pro SQL migrations and Edge Functions are preserved as reference only; they have not been executed or deployed.
- GitHub Actions CI has passed dependency audit, TypeScript validation and production build for the latest deployed main commit.
- Cloudflare Workers Builds is connected to `main` with automatic production builds enabled. The application was deployed on 2026-12-04 at https://sophal-gmao.aminegounani9.workers.dev.

## Target system-of-record decision

The target is **one canonical SOPHAL GMAO database and API** for both modules. A dedicated SOPHAL GMAO Supabase project is the recommended implementation, initially in non-production, followed by a separately approved production environment.

The existing Engineering and Stock Pro Supabase projects must remain unchanged during design and migration. They are migration sources only; after approved migration and reconciliation they must not remain separate writable systems of record. The canonical project, region, migration window and cutover approval are not yet configured or confirmed.

## Unified domain ownership

| Domain | Owner inside the unified application |
|---|---|
| Company, site, department, unit, users, roles and assignments | Shared platform |
| Equipment identity and asset registry | Shared platform; Engineering owns technical lifecycle |
| Spare-part / product identity | Shared item catalogue |
| Warehouses, locations, balances and stock movements | Warehouse module |
| Breakdown, Work Orders, PM and Operating Time | Engineering module |
| Requests, reservations, issues and returns | Shared workflow; warehouse owns stock transaction |
| Actual consumption and part cost on Work Order | Engineering ledger referencing warehouse issue |
| Audit trail, notifications and reporting | Shared platform services |

## Implementation phases

### Phase 1 — Unified application foundation
- Replace nested Stock Pro mounting with normal feature-module routing inside the shared SOPHAL GMAO application.
- Create one shared sign-in/session context and one global navigation, header, notification centre, search and design system.
- Remove the second login flow from the integrated Stock Pro experience.
- Refactor module screens to consume shared platform services rather than initialize a separate app.
- Preserve mobile scanner capabilities in the same shared application.

### Phase 2 — Canonical data model and API
- Define organization, identity, roles, assignments, equipment, parts, warehouses, stock movements, work orders, PM, part requests, reservations, issues, consumption and audit entities.
- Use immutable UUIDs and company/site/unit scope; never join by tag or display name alone.
- Establish one authenticated API boundary with server-side authorization.
- Add transaction boundaries, idempotency keys, concurrency controls, audit events and reconciliation.
- Build the canonical schema in non-production only after review and approval.

### Phase 3 — Module integration
- Refactor Engineering screens to use the canonical platform API and durable storage.
- Refactor Stock Pro screens to use the same API, shared identity and shared catalogue.
- Implement Work Order → Part Request → Reservation → Issue / Return → Work Order Consumption.
- Resolve equipment and part QR/barcode scans to the same canonical records.
- Add notifications, global search, contextual navigation and consolidated reports.

### Phase 4 — Source migration and reconciliation
- Inventory and map all source schemas, constraints, RLS, RPCs, edge functions, files and record counts.
- Preserve source IDs in explicit migration mapping tables.
- Migrate a controlled non-production dataset and reconcile record counts, stock quantities, balances, foreign keys and financial totals.
- Run authorization, tenant isolation, unit-scope, concurrency, idempotency, backup/restore and end-to-end tests.
- Perform final migration and cutover only in an approved window with rollback readiness.
- Retire legacy writable paths only after sign-off; no permanent dual-write architecture.

### Phase 5 — Release readiness
- Full module parity, responsive/accessibility checks and mobile scanner tests.
- Automated unit, integration, API contract, authorization and end-to-end workflow tests.
- Observability, rate limits, CORS allowlist, secret scanning, dependency audit and backup/restore drill.
- Preview acceptance, production approval, rollback plan and post-deploy smoke tests.

## Non-negotiable safety controls

- No Production SQL migrations, grants, RLS edits, RPC/function/view changes, data imports, writes or cutover without explicit approval.
- No service_role or secret keys in browser bundles, Git history, CI logs or this public repository.
- No password hashes copied between systems; use controlled account invitation / password reset.
- No cross-company, cross-site or cross-unit data leakage.
- No fake operational data presented as real records.
- No direct browser writes to stock balances; every quantity change must be a traceable stock movement.
- No destructive sync or silent data overwrite; retain source records on conflict or failure.
- Keep original source repositories and both existing Supabase projects intact until approved migration and reconciliation are complete.
