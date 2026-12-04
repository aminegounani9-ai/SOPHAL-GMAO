# SOPHAL GMAO — Integration roadmap and release gates

## Objective

Deliver one responsive SOPHAL GMAO workspace that preserves the existing Engineering and Gestion Stock Pro capabilities while keeping their Supabase projects and ownership boundaries separate.

## Current implementation status

- PR #1, #2 and #3 were merged into `main`; PR #4 API changes were transferred directly to `main` and the superseded PR was closed.
- The unified shell and read-only Cloudflare Worker API foundation are on `main`.
- The full Stock Pro frontend source tree, CSS, assets, supporting libraries, Edge Function source and migration references have been imported. The Stock Pro application is mounted under **Gestion de stock**.
- The Stock Pro browser client requires explicit `VITE_SUPABASE_URL` and `VITE_SUPABASE_PUBLISHABLE_KEY` configuration. No default Production connection is enabled.
- Engineering frontend source, styles, i18n, assets and its legacy backend reference have been imported. Engineering is not yet activated.
- The legacy Engineering backend uses Express and SQL.js and must be redesigned for durable storage and security before any Production connection.
- A 29-endpoint legacy Engineering API inventory and route-by-route migration checklist is documented in `docs/ENGINEERING-API-INVENTORY.md`; no route was activated by this audit.
- A read-only live Supabase security readiness audit is documented in `docs/SECURITY-READINESS-AUDIT.md`. Engineering and Stock Pro Production connections and cross-system sync remain blocked pending remediation and negative authorization tests.
- Stock Pro SQL migrations and Edge Functions are preserved as reference only; they have not been executed or deployed.
- Current GitHub Actions run passed `npm install`, `npm run typecheck` and `npm run build`.
- The root `xlsx` dependency is pinned to the official SheetJS 0.20.3 CDN tarball to replace the vulnerable npm 0.18.5 release. GitHub Actions run #9 passed dependency audit, TypeScript validation and production build. Cloudflare production build also resolved SheetJS 0.20.3, built all 1,899 modules and deployed 46 static assets successfully.
- Cloudflare Workers Builds is connected to the `main` branch with automatic production builds enabled. The unified app was deployed successfully on 2026-12-04 at https://sophal-gmao.aminegounani9.workers.dev.
- The deployed shell and Stock Pro source assets are available. Stock Pro still requires approved Supabase environment configuration; Engineering backend and cross-system writes remain disabled pending security remediation.

## Source systems (read-only reference)

- Engineering source: `merouane-eng/Engineering`
  - React client, CSS, i18n, PWA assets and original Express backend reference are retained.
  - Backend uses a local SQL.js persistence model; it is not directly deployable to Cloudflare Workers.
- Stock Pro source: `aminegounani9-ai/gestion-stock-pro`
  - React 19 + TypeScript + Vite + Supabase.
  - The complete frontend source and supporting public assets are imported and mounted.
  - Supabase Edge Functions and migration scripts are preserved as non-executed source references.

## System ownership

| Domain | System of record | Integration rule |
|---|---|---|
| Equipment technical master, breakdowns, PM plans/execution, Operating Time | Engineering | Stock Pro receives only the approved equipment reference/sync payload |
| Companies, warehouses, parts catalogue, stock balances/movements, requests/reservations, purchasing, inventory, returns, finance | Stock Pro | Engineering may request/consume parts only through an authenticated, auditable workflow |
| Identity and access | Each source system initially | No password-hash migration or shared credentials |
| Cross-system equipment identity | Integration layer | Stable source UUID + company/site/unit scope; never equipment tag alone |

## Remaining work

### Phase A — Stock Pro environment and acceptance
- Configure non-production Supabase URL and publishable key.
- Test login, session handling, tenant/company isolation and all role scopes.
- Test stock movements, purchase/sales transactions, reservations and negative-stock controls.
- Test QR/barcode scanner on HTTPS and real mobile devices.
- Confirm each source Edge Function's deployed version before using it.

### Phase B — Engineering backend migration
- Inventory every Express route, SQL.js table, transaction and file dependency.
- Design durable data access and backup/restore before moving any write path.
- Port read-only routes first; then write routes behind explicit feature flags.
- Remediate the Engineering security findings and run negative authorization tests.
- Do not connect Engineering Production until all critical findings are closed and independently verified.

### Phase C — Cross-system workflows
- Equipment-to-stock reference sync using immutable UUID mapping plus company/site/unit.
- Maintenance spare-part request → warehouse reservation → issue/return → Engineering work-order reference.
- Idempotent retries, reconciliation screen, audit trail and dead-letter handling.
- Validate the semantics of the source intervention-parts records before mapping them to stock movements.

### Phase D — Release readiness
- Full module parity, accessibility and responsive checks.
- Automated unit, integration, authorization, API contract and end-to-end tests.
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
