# SOPHAL GMAO — Integration roadmap and release gates

## Objective

Deliver one responsive SOPHAL GMAO workspace that preserves the existing Engineering and Gestion Stock Pro capabilities while keeping their Supabase projects and ownership boundaries separate.

## Source systems (read-only reference)

- Engineering source: `merouane-eng/Engineering`
  - React client currently concentrated in `client/src/main.jsx`.
  - Node/Express API in `server/server.js`; repository documentation identifies a local SQLite/sql.js data store.
  - Existing areas include dashboard, equipment register, breakdown/work orders, preventive maintenance, Operating Time, technician/personnel workflows and maintenance KPIs.
- Stock Pro source: `aminegounani9-ai/gestion-stock-pro`
  - React 19 + TypeScript + Vite + Supabase.
  - Existing screens/components cover organisation, equipment references, spare parts, warehouse/mobile warehouse, stock dashboard, purchasing, sales, transfers, inventory, returns, expenses, payments, reports, projects, user/owner controls, import/export and scanning.
  - Supabase RLS and company scoping are part of the business logic and must be preserved.

The original repositories remain unchanged by work in this unified repository.

## System ownership

| Domain | System of record | Integration rule |
|---|---|---|
| Equipment technical master, breakdowns, PM plans/execution, Operating Time | Engineering | Stock Pro receives only the approved equipment reference/sync payload |
| Companies, warehouses, parts catalogue, stock balances/movements, requests/reservations, purchasing, inventory, returns, finance | Stock Pro | Engineering may request/consume parts only through an authenticated, auditable workflow |
| Identity and access | Each source system initially | No password-hash migration or shared credentials |
| Cross-system equipment identity | Integration layer | Stable source UUID + company/site/unit scope; never equipment tag alone |

## Target architecture

1. Unified React shell and navigation in this repository.
2. Separate source adapters for Engineering and Stock Pro; no direct cross-database joins.
3. Cloudflare Worker as the integration/API boundary. It validates identity, tenant/company scope, request shape, idempotency and audit metadata.
4. Stock Pro remains connected to its own Supabase project through its existing publishable client and RLS model.
5. Engineering's current Express + SQLite/sql.js backend is not a drop-in Cloudflare Worker workload. Before migration, decide and implement a durable storage strategy and port each API route with parity tests. Do not deploy a Worker that writes to ephemeral local files.
6. Cross-system synchronization uses an outbox/inbox pattern with source_system, source_id, event_id/idempotency_key, occurred_at, status, attempts and sanitized error metadata. Retry safely; never delete source records after a failed sync.

## Implementation phases

### Phase 1 — Foundation (completed)
- Cloudflare Worker + Static Assets shell.
- Responsive unified navigation and health endpoint.
- Read-only versioned API status endpoint.
- CI typecheck/build workflow on `main`.
- Architecture, module inventory, compatibility assessment and release gates.

### Phase 2 — Preserve and mount source applications (next)
- Import source UI and assets into isolated workspaces/packages without changing source behavior.
- Establish shared design tokens, route boundaries and error boundaries.
- Keep each source app's auth/session and API adapter isolated.
- Add parity checklist for every source module before replacing any original screen.

### Phase 3 — Engineering runtime migration
- Inventory every Express route, SQLite table, transaction and file dependency.
- Design durable data access and backup/restore before moving any write path.
- Port read-only routes first; then write routes behind explicit feature flags.
- Resolve the existing Engineering anonymous-access/RLS/grant findings in a controlled, reviewed remediation project.
- Add negative authorization tests for anonymous, technician, supervisor and admin roles.
- Do not connect the unified browser UI to Engineering Production until all P0 findings are closed and independently verified.

### Phase 4 — Stock Pro integration
- Preserve company_id isolation and existing RLS policies.
- Use environment-scoped public Supabase URL/publishable key only.
- Add integration tests for cross-company access denial, role permissions, negative stock prevention and transaction atomicity.
- Do not migrate, recreate or truncate the Stock Pro Production schema.

### Phase 5 — Cross-system workflows
- Equipment-to-stock reference sync using immutable UUID mapping plus company/site/unit.
- Maintenance spare-part request → warehouse reservation → issue/return → Engineering work-order reference.
- Idempotent retries, reconciliation screen, audit trail and dead-letter handling.
- Do not assume the current `panne_pieces` relationship is equivalent to a stock movement; validate semantics first.

### Phase 6 — Release readiness
- Full module parity, accessibility and responsive checks (desktop/tablet/mobile).
- Automated unit, integration, RLS/authorization, API contract and end-to-end tests.
- Backup/restore drill, observability, rate limits, CORS allowlist, secret scanning and dependency audit.
- Preview sign-off, rollback plan, Production deployment approval and post-deploy smoke tests.

## Non-negotiable safety controls

- No Production SQL migrations, grants, RLS edits, RPC changes, data imports or deployments without explicit approval.
- No service_role or secret keys in browser bundles, Git history, CI logs or this public repository.
- No password hashes copied between systems.
- No fake operational data presented as real records.
- No cross-company queries or broad fallback policies.
- No destructive sync; retain source data on conflict or failure.
- Keep original repositories and both Supabase projects intact.

## Current verified status

- PR #1, #2 and #3 were merged into `main`.
- PR #4's API foundation changes were transferred directly to `main`; the old PR was closed as superseded to avoid conflicting branch work.
- The latest GitHub Actions run for the current main commit completed `npm install`, `npm run typecheck` and `npm run build` successfully.
- The workflow now triggers on pushes to `main`.
- Cloudflare account connection/deployment has not been confirmed.
- The real Engineering and Stock Pro business modules have not yet been imported or connected.
