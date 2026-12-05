# Stock Pro source integration

Original source of truth: [aminegounani9-ai/gestion-stock-pro](https://github.com/aminegounani9-ai/gestion-stock-pro), reviewed at `0efed323d60dff1bd68517b7320ffb509dc4bf88`.

The original repository and its source Supabase project (`kguywkmfiddztkpotmbo`) are protected read-only. Never edit, deploy, reconfigure, or write to them from SOPHAL GMAO.

## Source-derived modules in SOPHAL GMAO

The `src/` folder contains source-derived components adapted to the unified SOPHAL GMAO shell, shared navigation, target Supabase client and Engineering/warehouse relationships. Adaptations are limited to this repository; the original Stock Pro source remains unchanged.

The integrated workspace includes:
- Spare parts catalogue, technical details and compatibility
- Equipment management and equipment-to-parts workflows
- Mobile Warehouse Assistant and QR/barcode scanner
- Stock operations, warehouses, locations and warehouse map
- Spare-part requests, reservations and issue controls
- Organization, user/scope management and control centers
- Projects, reporting and import/export tools

Retired commercial screens (purchases, sales, expenses, payments, customers, returns, lots/expiry and suppliers) remain absent from active navigation. Do not restore them without explicit approval and do not drop their historical schema/data.

## Original database scripts

The original Supabase migrations and Edge Functions are retained under `source-reference/` for traceability. They are reference files only and are not automatically executed or deployed to the target project.

The target app uses only `VITE_SUPABASE_URL` and `VITE_SUPABASE_PUBLISHABLE_KEY`. Never put a `service_role` or `sb_secret` key in browser variables.

## Data protection

Source-to-target imports must retain source identifiers, tenant scope and provenance. Do not merge records by names alone. All new operational writes belong to the SOPHAL GMAO target; never write target changes back to the original Stock Pro source.

See [source preservation policy](../../docs/SOURCE-PRESERVATION-AND-DATA-BOUNDARY.md).
