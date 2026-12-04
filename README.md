# SOPHAL GMAO

Unified maintenance and stock-management platform for SOPHAL.

## Repository workflow

- The active development branch is `main`.
- Changes are committed directly to `main`; no feature branches are used for this project.
- The Engineering and Gestion Stock Pro source repositories remain unchanged.
- Their Supabase projects remain separate and are not connected by this foundation.
- No Production data, schema, RLS policies, grants, functions or users are modified by this repository setup.

## Current implementation status

The repository contains the unified React/Vite preview shell, Cloudflare Worker static-asset configuration, a read-only versioned API foundation, architecture documentation, source compatibility assessment and module inventory.

The following API routes are available in the Worker foundation:

- `GET /api/health` — Worker liveness check.
- `GET /api/v1/system/status` — read-only integration status.
- Unknown `/api/*` routes return JSON 404.
- Non-GET API requests return JSON 405.

Engineering and Stock Pro integrations remain explicitly disabled. A healthy Worker does not mean that business modules or Production databases are connected.

## Local validation

```bash
npm install
npm run typecheck
npm run build
```

## Cloudflare Worker

- Repository: `aminegounani9-ai/SOPHAL-GMAO`
- Production branch setting: `main`
- Framework preset: Vite
- Root directory: `/`
- Build command: `npm run build`
- Build output directory: `dist`
- Deploy command: `npx wrangler deploy`
- Node.js: 22
- Worker name: `sophal-gmao`

Cloudflare account connection and deployment are separate steps and have not been performed by this repository change. Do not route Production traffic until authentication, authorization, module integration and security release gates are completed.

## Architecture and safety

- Keep Engineering and Stock Pro data clients and source ownership boundaries separate.
- Never put Supabase service-role keys or private API secrets in browser variables or this public repository.
- Engineering must not be connected until its security findings are remediated and independently tested.
- Preserve Stock Pro company/tenant scope on every query and mutation.
- No database migrations, Production writes, RLS changes or credential changes are part of this foundation.

## Functional domains to preserve

Engineering: equipment, breakdowns, preventive maintenance, PM execution, operating time, personnel references, SOPs and maintenance KPIs.

Gestion Stock Pro: organisation, equipment references, warehouses, catalogue, stock, requests, reservations, transfers, purchasing, inventory, returns, projects, finance and mobile warehouse scanning.

See `docs/` for architecture, data mapping, module inventory, API contract, compatibility assessment, security plan and roadmap.
