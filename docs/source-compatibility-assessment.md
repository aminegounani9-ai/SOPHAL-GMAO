# Source compatibility assessment

Read-only review of the two source repositories on their current `main` branches. No source repository was modified.

## Engineering source

Repository: `merouane-eng/Engineering`

Observed structure:
- Separate `client/` Vite frontend and `server/server.js` Express backend.
- Backend implementation is a single large server file (approximately 66 KB at the time of review).
- Dependencies include Express, bcryptjs and sql.js; React 18 is used by the frontend.
- The root package scripts run the Express server and Vite client separately.
- The source uses a local SQL.js database model. This cannot be treated as durable Cloudflare Worker storage without a deliberate persistence redesign.

Integration consequence:
- Do not copy the Express server into a Worker or deploy it as-is.
- Inventory every route, middleware, SQL.js persistence operation, authentication path and file upload before porting.
- Preserve the source database and define a backup/export/import plan before any storage conversion.
- Replace local persistence with an approved durable data service only after schema and data migration design is reviewed.
- Do not migrate password hashes or weaken the existing authentication boundary.

## Gestion Stock Pro source

Repository: `aminegounani9-ai/gestion-stock-pro`

Observed structure:
- React 19 + TypeScript + Vite application.
- Supabase JS client is a direct frontend dependency.
- Barcode/QR scanning uses `@zxing/browser`.
- Spreadsheet support uses `xlsx`.
- The `src/` tree contains substantial business modules, including organisation, equipment, spare parts, stock operations, mobile warehouse assistant, users, projects, reporting and control-center components.
- The main application and several modules are large, so integration must preserve module boundaries and imported styles/assets.

Integration consequence:
- Reuse the existing module source rather than rebuilding lookalike placeholder screens.
- Keep the Stock Pro Supabase project and tenant/company authorization model separate.
- Centralize Supabase client initialization and environment validation; never expose service-role credentials.
- Confirm each module's imports, storage usage, RPC dependencies and RLS assumptions before mounting it in the unified shell.
- Keep the mobile warehouse scanning workflow available and test it on real mobile browsers/devices.

## Unified application strategy

1. Keep each source application intact as the rollback reference.
2. Import one bounded module group at a time into isolated folders under the unified repository.
3. Resolve React/dependency version differences deliberately; do not blindly merge package manifests.
4. Establish route ownership and shared design tokens before changing source module internals.
5. Keep Engineering and Stock Pro data clients separate and server-side secrets out of browser bundles.
6. Add integration tests for login, role boundaries, company isolation, work-order-to-spare-part flow and mobile scanning.
7. Only activate real data after security gates and explicit Production approval.

## Current limitation

This assessment is not a completed source-code import. The unified repository still contains the preview shell and read-only API foundation only. No real Engineering or Stock Pro business module is active yet.
