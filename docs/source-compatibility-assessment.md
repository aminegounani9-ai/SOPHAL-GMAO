# Source compatibility assessment

**Last reviewed:** 5 December 2026  
**Rule:** Both original applications and their source databases are protected read-only inputs. All changes in this project are confined to SOPHAL GMAO.

## Engineering source

Repository: [merouane-eng/Engineering](https://github.com/merouane-eng/Engineering)  
Reviewed source revision: `c142a7a6db00f559b7edb3972bf1fe28f3f4d629`  
Source Supabase project: `ceetfduiikmnbahpmxbp`

Observed structure:
- React 18 + Vite client.
- Express backend in `server/server.js`, with SQL.js and a local `data.db`.
- Backend API routes cover authentication, dashboard, machines, effectif, breakdowns, PM, Operating Time, spare parts and reference tables.
- The backend also reads selected tables from its configured Supabase project.
- Source SQL includes `pieces_rechange`, `pieces_machines` and `pieces_utilisees`.

SOPHAL GMAO integration:
- The active unified Engineering workspace is `src/EngineeringApp.tsx`, built against the target Supabase model.
- It covers Vue générale, equipment, personnel, breakdown/WO entry and history, PM planning/execution, Operating Time, technical parts, warehouse requests, SOP, settings/reference lists and reliability statistics.
- The old React client under `integrations/engineering/` is a compatibility/reference copy, not the active workspace.
- The old Express/SQL.js backend is not deployed. It must not be copied into a Worker or connected directly to target Production.
- Target-side canonical mappings use `org_equipment`, `effectif`, `pannes`, PM tables, `operating_time`, technical part references and Stock Pro request/ledger tables.
- Preserve source IDs/provenance and keep unmatched or ambiguous equipment/part records for review.

## Gestion Stock Pro source

Repository: [aminegounani9-ai/gestion-stock-pro](https://github.com/aminegounani9-ai/gestion-stock-pro)  
Reviewed source revision: `0efed323d60dff1bd68517b7320ffb509dc4bf88`  
Source Supabase project: `kguywkmfiddztkpotmbo`

Observed structure:
- React 19 + TypeScript + Vite with Supabase JS.
- QR/barcode support through `@zxing/browser`, spreadsheet import/export, organisation, equipment, spare parts, stock operations, mobile warehouse, users, projects, reporting and control-center modules.
- Source migrations and Edge Functions are preserved as reference files under `integrations/stock-pro/source-reference/`.

SOPHAL GMAO integration:
- The source-derived Stock Pro modules are mounted under the unified SOPHAL GMAO shell and adapted to the target Supabase client and shared Engineering/warehouse equipment model.
- The original Stock Pro project and source database remain unchanged.
- The retired commercial screens remain absent from active navigation; their schema and historical records are not to be deleted.
- Source migration and Edge Function references are not automatically applied to the target. Target migrations must be compared with the live target schema and separately reviewed.
- Keep the mobile warehouse scanning and issue workflows available; verify them on real mobile browsers and devices.

## Unified data and ownership model

- Engineering remains the domain owner for equipment technical identity, breakdowns, PM, Operating Time, SOP and maintenance personnel records.
- Stock Pro remains the domain owner for product/part catalogue, warehouses, stock ledger, requests, reservations, transfers and inventory.
- SOPHAL GMAO uses the target project `hjuidamnavreywfguhww`; it does not redirect either original app to this project.
- Shared equipment and spare-part relationships use stable identifiers and explicit cross-reference records.
- A WO-linked spare-part request must not decrement stock at creation. Actual issue creates the stock movement.
- Do not invent historical issues from a breakdown's free-text consumed-parts field.
- No automatic target-to-source writes or bidirectional synchronization are allowed.

## Verification snapshot

Target-side counts verified read-only on 5 December 2026:
- 446 canonical equipment
- 999 breakdowns
- 1,356 planned PM
- 1,331 completed PM
- 2,598 Operating Time rows
- 140 Engineering personnel and 241 personnel/unit links
- 42 stock products, 41 technical part details
- 11 spare-part requests and 11 request lines
- 15 stock movements
- 76 equipment/part compatibility records
- 0 SOP records and 0 reference-list records

The prior migration audit reports 443/443 source Engineering equipment tags found in the target; the three additional target equipment records are retained. The Stock Pro migration selected only the SOPHAL SPA tenant, not other tenant/demo data.

These counts confirm target contents only. Direct read access to the source Supabase projects was not available through the currently linked Supabase session during this review, so no new source-side query or write was performed. Full parity, Storage-object checksums and end-to-end acceptance remain separate release gates.

## Preservation and release controls

See [SOURCE-PRESERVATION-AND-DATA-BOUNDARY.md](SOURCE-PRESERVATION-AND-DATA-BOUNDARY.md) for the mandatory no-touch policy, source revision references, safe migration sequence and production acceptance gates.
