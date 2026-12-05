# SOPHAL GMAO — Unified architecture

## Objective

SOPHAL GMAO is one maintenance-and-stock operations platform, not two applications embedded in one shell. Users authenticate once, navigate one workspace, and work against one canonical operational data model.

## Audit baseline (2026-12-05)

- The root Vite application mounts one React application through `src/App.tsx`.
- The integrated application has one Supabase client and one authenticated session in `integrations/stock-pro/src/App.tsx`.
- Engineering workflows are rendered through `src/EngineeringApp.tsx`; the shared operations shell renders the global dashboard, stock operations, mobile assistant, user administration and reports.
- The sidebar previously separated `engineering` and `warehouse` into two top-level navigation groups. This was a visible product-level split even though both areas already used the same application and Supabase project.
- The public schema already contains cross-domain links: `pannes` to `org_equipment`, `pm_programmees` and `pm_realisees` to `org_equipment`, `operating_time` to `org_equipment`, `engineering_stock_work_order_links` to both `pannes` and `spare_part_requests`, request items to stock products, and stock movements to stock records.
- The database contains substantial live operational history (equipment, breakdowns, PM plans and completions, operating time, spare-part requests, products and stock movements). All migrations must therefore be additive, preflighted and reversible.

## Product navigation

The sidebar now groups all Engineering and warehouse pages under one **Opérations GMAO intégrées / Integrated GMAO Operations** section. The global dashboard, performance/reporting and administration remain shared platform areas. This is a navigation and product-identity consolidation; it does not falsely claim that every workflow has already passed end-to-end tests.

## Canonical domain model

| Domain | Canonical records | Rule |
|---|---|---|
| Company / tenant | `companies` | Every business record remains company-scoped |
| People and access | `company_members`, `user_scope_assignments`, `user_module_permissions`, Engineering personnel records | One login and one access-control surface; identity reconciliation must be explicit |
| Equipment | `org_equipment` | One shared equipment identity and QR/tag |
| Spare-part catalogue | `products` + `spare_part_details` | One stock product with technical extension |
| Work orders / breakdowns | `pannes` | Engineering source record |
| Preventive maintenance | `pm_programmees`, `pm_realisees` | Linked to canonical equipment |
| Operating time | `operating_time` | Linked to canonical equipment |
| Store requests | `spare_part_requests`, `spare_part_request_items` | Request header and lines |
| WO-request bridge | `engineering_stock_work_order_links` | Company-scoped link between WO and store request |
| Stock ledger | `stock_movements` | Authoritative stock movement history |

## Required end-to-end lifecycle

1. Create or select an equipment record from the shared equipment register.
2. Create a breakdown/work order referencing that equipment.
3. Create a spare-part request from the WO; preserve the WO, equipment and company references.
4. Approve the request and reserve stock without reducing on-hand stock prematurely.
5. Confirm physical issue in the warehouse; write the stock movement transactionally and update issued quantities.
6. Reflect request status, consumed parts, estimated material cost and downtime in the WO and equipment history.
7. Close the WO only after required intervention fields and material reconciliation are complete.

The stock ledger remains authoritative. Request creation or approval must not create an outgoing movement. Only confirmed issue creates the outgoing movement.

## Dashboard contract

- **Global dashboard:** equipment status, open work orders, overdue PM, pending store requests, low stock, transfers/inventory alerts, recent activity and total operational costs where source data is reliable.
- **Engineering reliability dashboard:** MTBF, MTTR, availability, downtime, PM compliance, repeat failures, equipment ranking, material cost and labor cost only where validated labor-rate data exists.
- Costs based on current catalogue purchase price must be labelled as estimates when historical issue unit cost is absent. Never imply that estimated parts cost includes labor.

## User and assignment model

- Keep one Supabase Auth identity per person.
- Use one shared user administration surface.
- Reconcile Engineering personnel records with authenticated memberships only through verified stable identifiers and reviewed matches; do not auto-link by display name.
- Preserve scope assignments (site, unit, service, equipment, warehouse) and module permissions as separate dimensions with explicit precedence.
- Do not create Auth users, promote roles, or relax RLS as part of UI consolidation.

## Mobile operations

The mobile assistant is a responsive entry point into the same GMAO workflows: equipment QR lookup, breakdown/WO, PM, operating time, WO-linked spare-part request, request status, equipment history, and SOP access. It must use the same records and permission checks as desktop.

## Implementation sequence

1. **Completed in this phase:** audit baseline documented; Engineering and warehouse navigation consolidated into one operations group; product identity changed to a single GMAO platform.
2. **Next:** inventory and remove duplicated client-side data fetching/state where safe; introduce shared typed domain services/hooks for equipment, requests, stock and permissions.
3. **Next:** harden WO → request → approval/reservation → issue → WO reconciliation with transactional RPC tests.
4. **Next:** reconcile user identity and assignment records without guessing or provisioning accounts.
5. **Next:** run role-based browser tests (technician, shift leader, supervisor, warehouse, admin), mobile QR/camera tests, and dashboard metric validation.
6. **Release gate:** typecheck, production build, Cloudflare Pages deployment from `main`, then verify deployment commit and stages.

## Safety constraints

- Do not delete, truncate, or bulk-rewrite operational records.
- Do not replace Supabase/PostgreSQL: its relational constraints and transactions fit this GMAO domain.
- Do not modify Auth accounts, RLS policies, or role grants without an explicit, reviewed security change.
- Never claim workflow completion from a successful frontend build alone.


## Implementation update — shared domain contract

The frontend now has a shared pure domain module at `src/gmao-domain.ts`:

- `normalizeGmaoStatus` normalizes status spelling, accents and separators.
- `isClosedGmaoStatus` is the common closure rule used by the Engineering KPI view and the global dashboard.
- `calculateReliabilityKpis` centralizes open/closed WO counts, downtime, MTTR, MTBF, availability and PM completion rate.

This prevents a closed WO from being treated as open in one dashboard simply because the two areas used different status lists. The shared helper does not write data and does not bypass database permissions.

The unified navigation labels now use one business vocabulary (maintenance, work orders, interventions, reliability, technical parts and spare-part requests) rather than presenting Engineering as a separate product. Engineering and Warehouse pages remain modules of the same Operations group.
