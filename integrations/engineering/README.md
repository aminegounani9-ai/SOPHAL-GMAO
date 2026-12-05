# Engineering source integration

Original source of truth: [merouane-eng/Engineering](https://github.com/merouane-eng/Engineering), reviewed at `c142a7a6db00f559b7edb3972bf1fe28f3f4d629`.

The original repository and its source database (`ceetfduiikmnbahpmxbp`) are protected read-only. Never edit, deploy, reconfigure, or write to them from SOPHAL GMAO.

## Role of this directory

- `src/` contains a source-derived compatibility frontend and adaptations made for the unified product. It is not the active Engineering workspace.
- `legacy-server/server.js.reference` is a reference to the original Express/SQL.js backend contract.
- The original backend expects a local `data.db` and selected Supabase REST tables. It is not deployed in SOPHAL GMAO and must not be copied directly into Cloudflare Workers.
- Original public Engineering assets are retained under `public/engineering/`.

## Active Engineering workspace

The live unified workspace is `src/EngineeringApp.tsx` in the repository root. It reads/writes only the SOPHAL GMAO target project using the target-side Engineering schema and controlled RPCs.

The active workspace includes equipment, personnel, breakdowns/WO, breakdown history, PM planning/execution, Operating Time, technical spare parts, WO-linked warehouse requests, SOP, reference settings and reliability KPIs.

## Data protection

No source database, Supabase project, employee account, source deployment or original production record is changed by the integration. Source-to-target data imports must preserve source IDs/provenance and must be reviewed for conflicts before writing. Do not synchronize target changes back into the original Engineering source.

See [source preservation policy](../../docs/SOURCE-PRESERVATION-AND-DATA-BOUNDARY.md).
