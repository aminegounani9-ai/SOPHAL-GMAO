# SOPHAL GMAO

Unified maintenance and stock-management platform for SOPHAL.

## Repository workflow

- The active development branch is `main`; changes are committed directly to it.
- Engineering and Gestion Stock Pro source repositories and source databases remain unchanged.
- Mandatory source protection, data ownership and migration rules: [docs/SOURCE-PRESERVATION-AND-DATA-BOUNDARY.md](docs/SOURCE-PRESERVATION-AND-DATA-BOUNDARY.md).
- The unified target Supabase project is `hjuidamnavreywfguhww` (SOPHAL-GMAO).
- No production cutover beyond the current Cloudflare Pages integration deployment is declared accepted until the remaining identity, Storage and end-to-end acceptance gates are passed.
- Preserve all existing operational records. Do not seed fake operational data or delete historical records.
- Modules removed from the active navigation must stay removed; do not drop their historical tables or restore their UI without explicit approval.

## Current implementation

- Unified SOPHAL GMAO shell with Vue générale, Maintenance Engineering, Gestion de stock and administration areas.
- Original Gestion Stock Pro React/TypeScript frontend integrated into the unified navigation.
- Active Warehouse workflows include spare parts, stock movements, warehouses, locations, transfers, inventory, requests, shared equipment, QR/barcode scanning, mobile warehouse assistant and reports.
- Retired commercial modules remain absent from the active product/navigation: Achats, Ventes, Dépenses, Paiements, Clients, Retours, Lots & péremption and Fournisseurs. Their historical schema/data must not be deleted as part of UI maintenance.
- Engineering maintenance records use the shared target database; the legacy Express/SQL.js backend remains inactive.
- Engineering and Warehouse share the canonical `org_equipment` equipment registry and equipment QR identity.
- Cloudflare Pages is the hosting target. The Pages project is connected to this GitHub repository and uses `main` as its only production branch. Preview deployments are disabled to avoid creating alternate preview links.

## Supabase environments

- Target project: `hjuidamnavreywfguhww` — SOPHAL-GMAO, Europe (Ireland), PostgreSQL 17, ACTIVE_HEALTHY.
- Engineering source: `ceetfduiikmnbahpmxbp` — read-only migration source.
- Gestion Stock Pro source: `kguywkmfiddztkpotmbo` — read-only migration source.
- Do not place service-role keys, database passwords or other secrets in browser variables, GitHub source, or chat. The frontend may use only the target project's publishable key.

### Reconciled operational snapshot

The latest source-to-target audit confirmed the following key datasets:

| Dataset | Verified target count |
|---|---:|
| Canonical equipment | 446 |
| Engineering source equipment tags found in target | 443 / 443 |
| Breakdowns | 999 |
| Planned PM | 1,356 |
| Completed PM | 1,331 |
| Operating Time | 2,598 |
| Engineering personnel | 140 |
| Stock products for Sophal SPA | 42 |
| Spare-part details | 41 |
| Stock warehouses | 2 |
| Stock movements | 15 |
| Stock requests | 11 |
| Project activity history | 58 |

The 3 additional target equipment records are retained. Only the Sophal SPA tenant was included from the Stock Pro source; other tenant/demo data was excluded. The audit verified key row counts, not every end-to-end business rule or every Storage object.

### Identity and security status

- The target Auth project currently has only its existing owner account active.
- Historical source company memberships and user-linked permission/scope/warehouse-access rows were preserved as staged records. Source Auth UUIDs do not automatically identify target Auth users, so these permissions are not effective until target users are invited/created and the rows are safely remapped.
- No passwords, password hashes, refresh tokens or active sessions were migrated.
- Security Advisor still reports items requiring individual review, including SECURITY DEFINER function findings and leaked-password protection being disabled. Do not describe the target as having zero security findings.
- The legacy source projects are not modified by the unified app maintenance work.

## Local development

```bash
npm install
cp .env.example .env.local
npm run dev
```

The frontend uses `VITE_SUPABASE_URL` and `VITE_SUPABASE_PUBLISHABLE_KEY` for the unified target project. Never expose a service-role or secret key in a `VITE_*` variable.

## Database and migration controls

- Engineering owns maintenance history, PM, breakdowns, operating time, SOP references and Engineering personnel data.
- Warehouse owns stock catalogue, warehouses, stock movements, spare-part requests, inventory and stock balances.
- No stock issue is synthesized from a historical breakdown parts record without evidence of an actual warehouse issue.
- Equipment and part mappings must use stable source identifiers and company/site validation.
- Preserve existing rows and schema when changing application UI. Any database migration must be additive or explicitly reviewed for compatibility; never drop data to make a UI change.
- The login rate limiter stores hashed keys and is callable only by the service role.
- PM completion is guarded by active membership, role/scope checks, row locking and duplicate-completion protection.
- Engineering spare-part request creation and its Work Order link use one database transaction.

## Validation and deployment

### GitHub

- `Verify SOPHAL GMAO` runs dependency audit, TypeScript validation and production build.
- `Preview build` runs TypeScript validation and production build.
- Run both checks against the exact commit intended for release.

### Cloudflare Pages

- Pages project: `sophal-gmao`
- Production branch: `main`
- Build command: `npm run build`
- Output directory: `dist`
- **Single canonical application URL: https://sophal-gmao.pages.dev** (stable project domain; use this link after every release).
- Preview deployments are disabled. Production deployments are triggered from `main` only; per-deployment `*.sophal-gmao.pages.dev` URLs are technical release aliases and must not be shared as the application URL.
- No external custom domain is currently attached to the Pages project.
- Latest successful deployment is verified through the Cloudflare Pages deployment API; verify the exact commit and successful build/deploy stages after every new change.
- Use `npm run deploy` only for a direct Pages deployment. It runs the production build and `wrangler pages deploy`; it must never deploy a Worker with `wrangler deploy`.
- Cloudflare Pages production and preview builds require `VITE_SUPABASE_URL` and `VITE_SUPABASE_PUBLISHABLE_KEY`.

## Remaining release gates

1. Invite/create the required target Auth users and remap staged memberships, module permissions, scopes and warehouse access to verified target UUIDs.
2. Transfer any required Storage binaries and verify object counts/checksums.
3. Run tenant-isolation and role/scope acceptance tests using dedicated test identities.
4. Exercise the full Work Order → stock request → reservation → issue/consumption workflow in a controlled test scope without changing historical production records.
5. Complete backup/restore and operational acceptance, then obtain explicit owner approval before declaring production cutover accepted.

## Module catalogue

See [docs/MODULE-CATALOG.md](docs/MODULE-CATALOG.md) for the active module inventory, workflows, data-coverage snapshot and historical-module boundaries. Empty operational registers remain empty until real SOPHAL records are entered; no sample records are presented as production data.
