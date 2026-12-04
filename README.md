# SOPHAL GMAO

Unified maintenance and stock-management platform for SOPHAL.

## Repository workflow

- The active development branch is `main`.
- All changes are committed directly to `main`; no feature branches are used.
- The Engineering and Gestion Stock Pro source repositories and source databases remain unchanged.
- A dedicated target Supabase project, `SOPHAL-GMAO`, has been created and is healthy.
- The target now contains the integrated application schema and a partial operational dataset. It is not yet certified as a complete, reconciled migration from both source systems.
- No production cutover is authorized or performed.

## Current implementation

- Professional SOPHAL GMAO shell with navigation for Vue générale, Maintenance Engineering, Gestion de stock and Sécurité.
- Original Gestion Stock Pro React/TypeScript frontend and its business modules imported and mounted from the unified navigation.
- Unified Warehouse workflows include catalogue, stock movements, warehouses, locations, transfers, inventory, spare parts, requests, equipment, scanner, mobile warehouse assistant and reports.
- Retired modules removed from the active product and target database: Achats, Ventes, Dépenses, Paiements, Clients, Retours, Lots & péremption, Fournisseurs.
- Original Engineering frontend, styles, i18n, assets and legacy backend source are preserved for controlled migration.
- Engineering maintenance records are now read from the shared target database. The legacy Express/SQL.js backend remains inactive; source-to-target reconciliation, identity mapping and authorization acceptance tests are still release gates.
- Original Stock Pro SQL migrations and Edge Functions are preserved as source references; they are not automatically executed against the new target.
- Cloudflare Worker exposes read-only `/api/health` and `/api/v1/system/status` routes.

## Supabase environments

- Target project: `hjuidamnavreywfguhww` — SOPHAL-GMAO, Europe (Ireland), PostgreSQL 17, ACTIVE_HEALTHY.
- Engineering source: `ceetfduiikmnbahpmxbp` — read-only migration source.
- Gestion Stock Pro source: `kguywkmfiddztkpotmbo` — read-only migration source.
- The target `public` schema contains application tables and operational rows. Verified snapshot: 446 canonical equipment, 999 breakdowns, 1,356 planned PM, 1,331 completed PM, 2,598 operating-time rows, 41 spare-part detail records, 15 stock movements and 6 stock balances.
- Latest advisors reported security/performance items requiring review (SECURITY DEFINER RPC authorization, leaked-password protection disabled, unindexed foreign keys, duplicate indexes and multiple permissive policies). Do not describe the target as having zero findings.
- Source projects have outstanding security findings. They must be assessed and their safe equivalents remediated in the target; source projects are not modified.
- Do not place service-role or secret keys in browser variables, GitHub, or chat.

## Local development

```bash
npm install
cp .env.example .env.local
npm run dev
```

The deployed frontend is configured for the target Supabase project through `VITE_SUPABASE_URL` and `VITE_SUPABASE_PUBLISHABLE_KEY`. Use only publishable keys in browser variables; never expose service-role or secret keys.

## Migration controls

The migration is governed by `docs/CONTROLLED-MIGRATION-RUNBOOK.md` and the structural baseline in `docs/schema-baseline.md`.

- Engineering owns maintenance history, PM, breakdowns, operating time, SOP references and employee directory data.
- Stock Pro owns company memberships, warehouses, product catalogue, stock movements, reservations, spare-part requests, inventory and stock balances. Retired commercial/return/lot/supplier modules are excluded from the active target.
- Password hashes, active sessions, refresh tokens and secrets are never migrated.
- No stock issue is synthesized from a historical breakdown parts record without evidence of an actual warehouse issue.
- Equipment and part mappings require stable source identifiers and company/site validation.
- Acceptance requires exact row counts, FK checks, stock ledger reconciliation, PM/downtime reconciliation, Storage checksums, tenant-isolation tests and a full work-order-to-stock workflow test.

## Validation and deployment

- GitHub Actions workflow `Verify SOPHAL GMAO` runs typecheck and production build.
- The last recorded run for the runbook commit succeeded.
- Cloudflare Worker: `sophal-gmao`
- URL: https://sophal-gmao.aminegounani9.workers.dev
- The deployed app is an operational integration build, but it is not yet an accepted production cutover: source reconciliation, identity/role validation, Storage transfer and end-to-end acceptance remain open.

## Remaining release gates

1. Obtain consistent, restricted exports of both source databases and Storage object manifests.
2. Apply the reviewed target schema and RLS policies, then import business data in FK dependency order.
3. Reconcile users through verified identities and issue new invitations/password resets.
4. Transfer Storage binaries and validate checksums.
5. Implement the unified authenticated API and atomic Work Order → request → reservation → issue → consumption workflow.
6. Pass tenant-isolation, role/scope, reconciliation, backup/restore and end-to-end tests.
7. Obtain explicit owner approval before production cutover.

See `docs/` and `integrations/` for implementation notes.


## Cloudflare Pages deployment

The production application is hosted on Cloudflare Pages from the `main` branch of this repository.

- Build command: `npm run build`
- Output directory: `dist`
- Required build environment variables: `VITE_SUPABASE_URL` and `VITE_SUPABASE_PUBLISHABLE_KEY`
- Production URL: https://sophal-gmao.pages.dev


## Module catalogue

The active Engineering, Warehouse, Project Management and Administration modules are documented in [docs/MODULE-CATALOG.md](docs/MODULE-CATALOG.md), including their workflows and the latest read-only data-coverage snapshot. The dashboard exposes a permission-filtered directory of all active modules. Empty operational registers are left empty until real SOPHAL records are entered; no sample records are presented as production data.
