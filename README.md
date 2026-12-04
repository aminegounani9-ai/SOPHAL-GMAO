# SOPHAL-GMAO

Unified maintenance and stock-management platform foundation.

## Current state

This branch provides a deployable Cloudflare Workers + Static Assets preview shell. It is **not yet the integrated production application**: Engineering and Stock Pro business modules and their data connections are not activated here.

## Cloudflare deployment settings

- Repository: `aminegounani9-ai/SOPHAL-GMAO`
- Initial preview branch: `deployment/cloudflare-preview`
- Framework preset: Vite
- Root directory: `/`
- Build command: `npm run build`
- Build output directory: `dist`
- Deploy command: `npx wrangler deploy`
- Node.js: 22 LTS
- Worker name: `sophal-gmao`

Connect GitHub in Cloudflare Workers & Pages, create a Worker from this repository, and configure the build settings above. Use the preview branch initially. Do not route production traffic until the preview is reviewed.

## Local checks

```bash
npm install
npm run typecheck
npm run build
npx wrangler deploy
```

## API foundation

- `GET /api/health`: Worker liveness check.
- `GET /api/v1/system/status`: read-only integration status; both source systems remain disabled until separately configured and approved.
- Unknown `/api/*` routes return JSON 404; non-GET methods return JSON 405.
- API responses are non-cacheable. No permissive CORS policy is enabled.

After deployment, open `https://<your-worker-subdomain>.workers.dev/api/health` and `https://<your-worker-subdomain>.workers.dev/api/v1/system/status`. A healthy Worker does not mean the business modules or databases are integrated.

See [API foundation contract](docs/api-foundation.md).

## Data and security boundaries

- No Supabase credentials are required for this preview.
- Never commit Supabase service-role keys or private API secrets.
- Engineering must not be connected until the anonymous-access findings are remediated and independently tested.
- Engineering and Stock Pro Supabase projects remain separate.
- This repository setup does not modify production schemas, RLS policies, grants, functions or records.

## Planned integration domains

Engineering: equipment, breakdowns, preventive maintenance, PM execution, operating time, personnel references, SOP and maintenance KPIs.

Stock Pro: organisation, equipment references, warehouses, catalogue, stock, requests, reservations, transfers, purchasing, repairs, inventory, returns, projects and finance.

All domains remain subject to source-system authorization and tenant-scope validation.
