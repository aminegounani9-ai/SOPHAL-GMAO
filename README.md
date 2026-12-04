# SOPHAL GMAO

Unified maintenance and stock-management platform for SOPHAL.

## Repository workflow

- The active development branch is `main`.
- All changes are committed directly to `main`; no feature branches are used.
- The Engineering and Gestion Stock Pro source repositories and source databases remain unchanged.
- A dedicated target Supabase project, `SOPHAL-GMAO`, has been created and is healthy.
- The target project is currently a clean foundation: no public business tables or operational records have been migrated.
- No production cutover is authorized or performed.

## Current implementation

- Professional SOPHAL GMAO shell with navigation for Vue générale, Maintenance Engineering, Gestion de stock and Sécurité.
- Original Gestion Stock Pro React/TypeScript frontend and its business modules imported and mounted from the unified navigation.
- Original Stock Pro CSS, scanner, mobile warehouse assistant, reports, project tools, equipment, spare-parts and stock workflows preserved.
- Original Engineering frontend, styles, i18n, assets and legacy backend source are preserved for controlled migration.
- Engineering backend remains inactive pending migration from legacy Express/SQL.js, identity reconciliation and authorization tests.
- Original Stock Pro SQL migrations and Edge Functions are preserved as source references; they are not automatically executed against the new target.
- Cloudflare Worker exposes read-only `/api/health` and `/api/v1/system/status` routes.

## Supabase environments

- Target project: `hjuidamnavreywfguhww` — SOPHAL-GMAO, Europe (Ireland), PostgreSQL 17, ACTIVE_HEALTHY.
- Engineering source: `ceetfduiikmnbahpmxbp` — read-only migration source.
- Gestion Stock Pro source: `kguywkmfiddztkpotmbo` — read-only migration source.
- The target currently has zero tables in the `public` schema. Supabase platform schemas (Auth, Storage, Realtime, etc.) are platform-managed and are not application tables.
- Target security, performance and health checks returned no findings at the last verification.
- Source projects have outstanding security findings. They must be assessed and their safe equivalents remediated in the target; source projects are not modified.
- Do not place service-role or secret keys in browser variables, GitHub, or chat.

## Local development

```bash
npm install
cp .env.example .env.local
npm run dev
```

The current browser configuration is intentionally not pointed at the new target until its reviewed schema, RLS policies and Auth flows are deployed. Use only publishable keys in browser variables.

## Migration controls

The migration is governed by `docs/CONTROLLED-MIGRATION-RUNBOOK.md` and the structural baseline in `docs/schema-baseline.md`.

- Engineering owns maintenance history, PM, breakdowns, operating time, SOP references and employee directory data.
- Stock Pro owns company memberships, warehouses, product catalogue, stock movements, reservations, purchasing and stock balances.
- Password hashes, active sessions, refresh tokens and secrets are never migrated.
- No stock issue is synthesized from a historical breakdown parts record without evidence of an actual warehouse issue.
- Equipment and part mappings require stable source identifiers and company/site validation.
- Acceptance requires exact row counts, FK checks, stock ledger reconciliation, PM/downtime reconciliation, Storage checksums, tenant-isolation tests and a full work-order-to-stock workflow test.

## Validation and deployment

- GitHub Actions workflow `Verify SOPHAL GMAO` runs typecheck and production build.
- The last recorded run for the runbook commit succeeded.
- Cloudflare Worker: `sophal-gmao`
- URL: https://sophal-gmao.aminegounani9.workers.dev
- The deployed app is an integration shell, not a completed unified production GMAO.

## Remaining release gates

1. Obtain consistent, restricted exports of both source databases and Storage object manifests.
2. Apply the reviewed target schema and RLS policies, then import business data in FK dependency order.
3. Reconcile users through verified identities and issue new invitations/password resets.
4. Transfer Storage binaries and validate checksums.
5. Implement the unified authenticated API and atomic Work Order → request → reservation → issue → consumption workflow.
6. Pass tenant-isolation, role/scope, reconciliation, backup/restore and end-to-end tests.
7. Obtain explicit owner approval before production cutover.

See `docs/` and `integrations/` for implementation notes.
