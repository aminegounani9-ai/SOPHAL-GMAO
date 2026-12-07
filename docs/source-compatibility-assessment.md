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

Target-side counts verified read-only on 7 December 2026:
- 446 canonical equipment; all 446 have both a canonical site and unit
- 1,000 breakdowns; all 1,000 are linked to canonical equipment
- 1,356 planned PM; 1,353 linked to canonical equipment
- 1,331 completed PM; 1,328 linked to canonical equipment
- 2,598 Operating Time rows; all linked to canonical equipment
- 140 Engineering personnel and 244 personnel/unit assignment rows
- 42 stock products, 41 technical part details
- 12 spare-part requests and 12 request lines
- 15 stock movements
- 76 equipment/part compatibility records
- 1 Engineering work-order / Stock request link

Preservation exceptions identified during the same read-only review:
- Six historical PM rows (three planned and three completed) reference tag `MLF-0003` in U5, but no canonical equipment with that tag exists. They remain unit-level historical records and were not force-linked.
- Of 244 `effectif_unites` assignment rows, 193 map to canonical units, 3 map to canonical services, and 48 legacy labels remain unresolved. No guessed mapping was applied.
- Eleven Stock requests carry a WO reference. Six references exactly match a breakdown WO, but five of those matches have a different equipment ID; only one is already linked and equipment-consistent. Five requests have no matching breakdown WO. The existing exact equipment validation remains in force; no mismatched request was auto-linked.
- The 69 user scope assignments inspected have valid referenced management/site/service/unit/equipment/warehouse IDs. Management-level scope selection is now available in the permission and assignment UI.
- The `engPeople` personnel module is now included in the Engineering navigation and permission matrix. It uses explicit module permission plus organizational scope; no user permission was silently granted by this change.

The prior migration audit reports 443/443 source Engineering equipment tags found in the target; the three additional target equipment records are retained. The Stock Pro migration selected only the SOPHAL SPA tenant, not other tenant/demo data. The original Engineering repository and its reviewed revision remain unchanged.

These counts confirm target contents only. Direct read access to the source Supabase projects was not available through the currently linked Supabase session during this review, so no new source-side query or write was performed. Full parity, Storage-object checksums and end-to-end acceptance remain separate release gates.

## Preservation and release controls

See [SOURCE-PRESERVATION-AND-DATA-BOUNDARY.md](SOURCE-PRESERVATION-AND-DATA-BOUNDARY.md) for the mandatory no-touch policy, source revision references, safe migration sequence and production acceptance gates.


## Engineering / Stock Pro part-reference reconciliation — 7 December 2026

A read-only audit found 4 Engineering part references and 5 machine/part compatibility rows. None of the 4 references is currently linked to a Stock Pro product, so none of the 5 machine/part rows can yet resolve to a Stock Pro SKU. The 76 Stock Pro equipment/part compatibility rows remain separate; 35 product/equipment pairs have multiple rows and one row is designation-only (no product ID). They were not merged or deduplicated.

The Engineering Parts screen now supports editing an existing Engineering reference and explicitly associating it with a Stock Pro product. The machine/part table displays the linked SKU and whether a matching Stock Pro equipment compatibility exists, when the signed-in user has Stock Pro visibility. This is a controlled manual reconciliation path; no product mapping or stock compatibility row is created automatically.


## Assignment inheritance — 7 December 2026

The canonical access hierarchy now follows the organisation tree: management → site → service → department → unit → equipment, with warehouse access resolved through its linked site/service/department/unit/equipment. User scope assignments can target management, site, service, department, unit, equipment or warehouse. RLS helper functions inherit parent assignments to the relevant child records; PostgreSQL RLS remains the enforcement boundary. Existing users were not granted additional permissions automatically.
