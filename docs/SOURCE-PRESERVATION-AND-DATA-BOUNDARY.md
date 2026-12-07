# Source preservation and data boundaries

**Last verified:** 7 December 2026  
**Scope:** SOPHAL GMAO only. This document is a protection rule for every future integration change.

## 1. Protected original sources

| Source | Original repository | Source database | Source of truth |
|---|---|---|---|
| Engineering | [merouane-eng/Engineering](https://github.com/merouane-eng/Engineering) | `ceetfduiikmnbahpmxbp` | Original Engineering repository and its own database |
| Gestion Stock Pro | [aminegounani9-ai/gestion-stock-pro](https://github.com/aminegounani9-ai/gestion-stock-pro) | `kguywkmfiddztkpotmbo` | Original Stock Pro repository and its own database |
| Unified target | [aminegounani9-ai/SOPHAL-GMAO](https://github.com/aminegounani9-ai/SOPHAL-GMAO) | `hjuidamnavreywfguhww` | SOPHAL GMAO target |

Read-only source revision references checked for this audit:
- Engineering `main`: `c142a7a6db00f559b7edb3972bf1fe28f3f4d629`
- Gestion Stock Pro `main`: `0efed323d60dff1bd68517b7320ffb509dc4bf88`
- SOPHAL GMAO `main`: `b7cd63a27b6b826b6983347dbb1641f479b002f9`

## 2. Non-negotiable preservation rules

1. Never commit, edit, delete, rename, reset, or reconfigure either original repository.
2. Never deploy, pause, migrate, alter schema, change RLS, alter Auth, or write records in either original source database.
3. Never change the original applications' database URLs, credentials, authentication, storage buckets, or deployment settings.
4. Implement changes only in the SOPHAL GMAO repository and target database, with additive and backward-compatible changes.
5. Treat original sources as read-only inputs. Data flow is source-to-target migration/import only; do not introduce automatic target-to-source writes or bidirectional sync.
6. Preserve original source identifiers and record provenance. Use explicit cross-reference IDs and idempotency keys. Never merge on name/description alone.
7. Unresolved matches become review exceptions. Never overwrite a source or target record to force a match.
8. Keep removed commercial screens out of active navigation. Their historical source code, schema and records must not be dropped or silently restored.

## 3. How the original applications are represented

### Engineering

- Original source is a React 18/Vite client plus an Express backend using SQL.js and a local `data.db` file.
- The legacy API also reads selected Engineering tables from its configured Supabase project.
- Do not deploy the legacy Express/SQL.js backend as a Cloudflare Worker or point it at the target database.
- The live unified Engineering workspace is `src/EngineeringApp.tsx`. It uses the target database and the target-side Engineering data model.
- `integrations/engineering/` is a source-derived compatibility/reference area. Its legacy frontend is not the active Engineering workspace and its legacy backend is not deployed.

### Gestion Stock Pro

- Original source is React 19 + TypeScript + Vite with its own Supabase client and tenant/company authorization model.
- `integrations/stock-pro/src/` contains the source-derived modules adapted for the SOPHAL GMAO shell and target client. Adaptations here do not authorize edits to the original repository.
- Original migration and Edge Function references are retained under `integrations/stock-pro/source-reference/`; they are not automatically executed or deployed.
- The active product must continue to omit the retired commercial modules identified in the root README and module catalogue. Keep their historical schema/data intact.

## 4. Target-side data snapshot

Read-only counts from target project `hjuidamnavreywfguhww` on 5 December 2026:

| Target dataset | Rows |
|---|---:|
| Engineering personnel (`effectif`) | 140 |
| Personnel/unit links (`effectif_unites`) | 241 |
| Breakdowns / work orders (`pannes`) | 999 |
| Planned PM (`pm_programmees`) | 1,356 |
| Completed PM (`pm_realisees`) | 1,331 |
| Operating Time (`operating_time`) | 2,598 |
| Canonical shared equipment (`org_equipment`) | 446 |
| Stock products (`products`) | 42 |
| Technical part details (`spare_part_details`) | 41 |
| Equipment/part links (`machine_pieces`) | 5 |
| Breakdown/part links (`panne_pieces`) | 1 |
| Equipment/part compatibility (`spare_part_equipment_compatibility`) | 76 |
| Spare-part requests (`spare_part_requests`) | 11 |
| Spare-part request lines (`spare_part_request_items`) | 11 |
| Stock movements (`stock_movements`) | 15 |
| SOP records (`sop`) | 0 |
| Reference-list records (`ref_listes`) | 0 |

The existing migration audit records 443/443 source Engineering equipment tags found in the target; the three additional target equipment records are retained. Only the SOPHAL SPA tenant dataset was selected from the Stock Pro source; other tenant/demo records were not imported.

**Important scope:** the 5 December table is a historical target-side snapshot, not proof that every source row or binary Storage object has been reconciled. A separate read-only source database audit was completed on 7 December 2026 using the dedicated Engineering and Stock Pro connections; no source database was modified.

## 5. Safe integration sequence

1. Read and snapshot the original schema/data without writes.
2. Record source commit, source project, row counts and file/object counts.
3. Map source records to target using stable source IDs and company scope.
4. Stage conflicts and unmapped records; do not guess.
5. Apply only approved target-side additive migrations/imports.
6. Verify row counts, checksums where applicable, FK integrity, tenant isolation and workflow behavior.
7. Keep source applications and source databases untouched after cutover; all future operational writes belong to the accepted target only after explicit owner approval.

## 6. Release gate

A successful build or Cloudflare deployment is not proof of source-data parity or workflow acceptance. Do not declare full production cutover until identity mapping, Storage reconciliation, role/tenant tests, Work Order-to-stock issue tests, backup/restore and owner acceptance are complete.


## 7. Read-only source database re-audit — 7 December 2026

The original source repositories and databases were rechecked after confirming the protected source revisions. Both source projects reported healthy/active status. The source repositories' current `main` commits still match the protected references above:

- Engineering: `c142a7a6db00f559b7edb3972bf1fe28f3f4d629`
- Gestion Stock Pro: `0efed323d60dff1bd68517b7320ffb509dc4bf88`

### Engineering source database

Read-only public-schema inventory and row counts:

| Dataset | Source rows |
|---|---:|
| Machines | 443 |
| Breakdowns / WO (`pannes`) | 1,000 |
| Planned PM | 1,356 |
| Completed PM | 1,331 |
| Operating Time | 2,598 |
| Personnel | 140 |
| Personnel/unit assignments | 241 |
| Technical parts | 4 |
| Machine/part links | 5 |
| Breakdown/part links | 1 |
| SOP | 0 |

### Gestion Stock Pro source database

The source database contains three company tenants. Only `Sophal SPA` (`496c6d2b-df22-4859-af96-48196b0a39c3`) is in scope for SOPHAL GMAO; records from `Company B` and `DEMO – Gestion Stock Pro` were excluded.

| SOPHAL SPA dataset | Source rows |
|---|---:|
| Warehouses | 2 |
| Product categories | 5 |
| Products | 42 |
| Stock movements | 15 |
| Spare-part details | 41 |
| Equipment/part compatibility | 76 |
| Spare-part requests | 11 |
| Spare-part request lines | 11 |

The all-tenant source totals are larger (54 products, 27 stock movements and 4 warehouses); those totals must not be imported wholesale into the SOPHAL tenant. The SOPHAL-scoped counts above match the current target counts audited on 7 December.

All public tables returned by the source schema inventories had RLS enabled. This is a schema-level observation only; it does not replace role/JWT testing or row-by-row data reconciliation.

### Preservation result

- Source repository heads and source database schemas were read only.
- No source rows, stock balances, movements, Auth users, RLS policies, functions, migrations, Storage objects or deployment settings were changed.
- No additional source-to-target import was performed.
- Source Storage objects, Auth identity parity, and complete row-level/checksum reconciliation remain separate acceptance gates.
