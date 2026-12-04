# SOPHAL GMAO

Unified maintenance and stock-management platform for SOPHAL.

## Repository workflow

- The active development branch is `main`.
- All changes are committed directly to `main`; no feature branches are used.
- The Engineering and Gestion Stock Pro source repositories remain unchanged.
- The two Supabase projects remain separate.
- No Production schema, RLS policy, grant, function or record has been modified by this repository work.

## Current implementation

- Professional SOPHAL GMAO shell with navigation for Vue générale, Maintenance Engineering, Gestion de stock and Sécurité.
- Original Gestion Stock Pro React/TypeScript frontend and its business modules imported and mounted from the unified navigation.
- Original Stock Pro CSS, scanner, mobile warehouse assistant, reports, project tools, equipment, spare-parts and stock workflows preserved.
- Stock Pro Supabase client now requires explicit environment configuration; no default Production connection is made.
- Original Engineering frontend, styles, i18n, assets and legacy backend source are preserved for controlled migration.
- Engineering is not activated yet because its legacy Express + SQL.js runtime and access-control model require migration and security verification.
- Original Stock Pro SQL migrations and Edge Functions are preserved as source references only; they are not automatically executed or deployed.
- Cloudflare Worker exposes read-only `/api/health` and `/api/v1/system/status` routes.

## Local development

```bash
npm install
cp .env.example .env.local
npm run dev
```

Set only the Stock Pro Supabase URL and publishable key in `.env.local` after confirming the target environment. Never place service-role or secret keys in browser variables.

## Validation

The current `main` commit passed GitHub Actions `npm install`, `npm run typecheck` and `npm run build`.

## Cloudflare

- Worker: `sophal-gmao`
- Production branch setting: `main`
- Build: `npm run build`
- Deploy: `npx wrangler deploy`
- Node.js: 22

Cloudflare Workers Builds is connected to this repository's `main` branch with automatic production builds enabled. The first production deployment of the unified app completed successfully on 2026-12-04. URL: https://sophal-gmao.aminegounani9.workers.dev

The deployed shell and Stock Pro source assets are available. Stock Pro still requires approved Supabase environment configuration; Engineering backend and cross-system writes remain disabled pending security remediation.

## Next integration gates

1. Configure Stock Pro environment variables and verify login, company isolation, role permissions and mobile scanning in a non-production test.
2. Migrate Engineering API routes from Express/SQL.js to a durable, reviewed backend.
3. Close Engineering security findings and pass negative authorization tests before Production access.
4. Implement equipment identity mapping and idempotent maintenance-to-warehouse workflows.
5. Complete module parity, end-to-end tests, backup/restore and release approval.

See `docs/` and `integrations/` for implementation notes.
