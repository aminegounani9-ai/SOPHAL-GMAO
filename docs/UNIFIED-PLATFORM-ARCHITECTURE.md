# SOPHAL GMAO — Unified application and data architecture

## Product decision

SOPHAL GMAO is one application, not two applications embedded in one another.

Engineering and Gestion Stock Pro are business modules in a single platform. They must share one navigation shell, one authenticated session, one authorization model, one design system, one API boundary, one audit trail, and one authoritative operational data store.

The imported source applications are migration inputs and compatibility references only. They are not independent runtime products in the target architecture.

## Target architecture

```text
SOPHAL GMAO Web / PWA
  ├── Shared shell, navigation, notifications and search
  ├── Shared sign-in, session and user profile
  ├── Maintenance Engineering module
  │     ├── Equipment / assets
  │     ├── Work orders and breakdowns
  │     ├── Preventive maintenance
  │     ├── Operating time and downtime
  │     ├── Reliability KPIs
  │     └── Technical documents / SOP
  ├── Stock & Warehouse module
  │     ├── Parts and product catalogue
  │     ├── Warehouses, bins and balances
  │     ├── Requests and reservations
  │     ├── Receipts, issues, transfers and returns
  │     ├── Purchasing, suppliers and inventory
  │     └── Mobile QR / barcode assistant
  └── Shared services
        ├── Organization / sites / units
        ├── Identity, roles and permissions
        ├── Equipment and part master references
        ├── Workflow / notifications
        ├── Audit log and attachments
        └── Reporting and analytics

             Single authenticated API boundary
                         |
             One canonical SOPHAL GMAO database
```

## Data ownership in the unified platform

| Shared business object | Authoritative owner in SOPHAL GMAO |
|---|---|
| Company, site, department, unit | Shared organization module |
| Users, roles, assignments and permissions | Shared identity / authorization |
| Equipment and asset identity | Shared asset registry; maintenance owns technical lifecycle |
| Spare parts / stock items | Shared item master; warehouse owns stock quantities |
| Warehouse, location and stock balance | Warehouse module |
| Work orders, breakdowns and PM plans | Engineering module |
| Part request from a work order | Shared workflow linking Engineering and Warehouse |
| Reservation, issue, return and stock movement | Warehouse module, transactionally linked to the request |
| Actual part consumption and cost on a work order | Engineering consumption ledger referencing the warehouse issue |
| Audit events and notifications | Shared platform services |

A single physical part or equipment item must have one immutable platform ID. A tag, SKU, barcode or display name is not sufficient as a cross-module identity. Every operational record must be scoped by company and, where applicable, site, unit and warehouse.

## Required end-to-end workflows

### Maintenance requests a spare part

1. Technician or supervisor creates a part request from a Work Order.
2. The request carries the Work Order ID, equipment ID, company/site/unit, requested item, quantity, priority and requester.
3. Warehouse sees the request in its queue without re-entering the data.
4. Warehouse validates availability and reserves the requested quantity.
5. Warehouse issues the part; the stock movement and issue document are committed together.
6. The Work Order receives the issued quantity, item reference, issue ID and actual cost.
7. Work Order closure reconciles requested, reserved, issued, returned and consumed quantities.

### Equipment and stock traceability

- The equipment registry is shared by both modules.
- A QR scan resolves one platform equipment ID and opens the appropriate equipment view.
- The equipment view shows maintenance history and the related part usage, subject to user permissions.
- A part scan resolves one platform item ID and shows stock, reservations and authorized issue/return actions.

### Transaction integrity

- No direct browser writes to stock balances.
- Every stock quantity change is represented by an immutable stock movement.
- Reservation and issue operations must be atomic and concurrency-safe.
- Each cross-module command carries an idempotency key to prevent duplicate requests or issues.
- Failed events remain visible for retry and reconciliation; they must never silently disappear.
- Audit events record actor, timestamp, source module, entity IDs, action and outcome.

## Canonical data store strategy

**Recommended target:** a dedicated non-production SOPHAL GMAO Supabase project as the canonical database and API backend, followed by a separately approved production environment.

The existing Engineering and Stock Pro Supabase projects remain untouched during design and migration. They become read-only legacy sources during the controlled migration window, then are retired only after reconciliation and explicit sign-off. Do not operate two writable systems of record after cutover.

This recommendation is not yet implemented. The canonical project, region, migration window and cutover approval remain decisions to confirm. No source data is copied and no database is modified by this architecture document.

## Migration rules

1. Inventory source schemas, constraints, RLS, RPCs, edge functions, files and record counts.
2. Define canonical entities and explicit source-to-target mappings.
3. Create a fresh non-production schema and security policies only after schema review.
4. Import a controlled, validated dataset with source IDs preserved in mapping tables.
5. Reconcile row counts, quantities, balances, foreign keys and totals before acceptance.
6. Run both modules against the same non-production backend and test the complete request-to-issue-to-consumption workflow.
7. Run tenant isolation, role, unit-scope, concurrency, idempotency, backup and restore tests.
8. Freeze source writes only during an approved cutover window; perform final delta migration and reconciliation.
9. Enable the unified production environment only after explicit approval and rollback readiness.

Never use dual-write as the permanent synchronization design. During migration, any temporary change capture must be controlled, observable, replayable and reconciled.

## Application experience requirements

- One sign-in and one session; no nested Stock Pro login.
- One global sidebar with grouped modules and a consistent page header.
- Shared global search across equipment, work orders, parts and requests, filtered by permissions.
- Contextual actions: create a part request directly from a Work Order; open the originating Work Order from a stock request.
- Shared notification centre for pending approvals, reservations, low stock and overdue maintenance.
- Responsive desktop and mobile layouts; mobile scanner opens the same unified equipment / item records.
- One language and theme preference across all modules.
- Module-level permissions are enforced by the API, not only hidden in the UI.

## Release gates and non-negotiable controls

- Keep the Engineering and Stock Pro source repositories unchanged.
- Keep the two existing Supabase projects unchanged until an approved migration plan exists.
- No Production migrations, RLS/grant/function/view changes, imports, writes or cutover without explicit approval.
- Never put service-role or secret keys in the browser, public repository or CI.
- Do not migrate password hashes. Use a controlled account invitation / password reset flow.
- No cross-company, cross-site or cross-unit data leakage.
- No fake operational records presented as real data.
- Do not declare synchronization complete until automated end-to-end tests prove the full workflow and reconciliation.

## Current implementation status — reviewed 7 December 2026

The root app loads the Stock Pro-derived host shell, which owns the authenticated Supabase session, company context, navigation, permissions, notifications, language and theme. The host imports the active `src/EngineeringApp.tsx` and `src/SophalDashboard.tsx` directly. Engineering receives the same authenticated user and company ID; it does not start a second login flow when embedded. The dashboard reads Engineering and Stock datasets from the same SOPHAL GMAO target project.

Already present in the target implementation:
- Shared company, site, department, service and unit context with a canonical `org_equipment.id` used by Engineering and Stock.
- Stock products and technical spare-part details, equipment compatibility links, spare-part requests, stock movements and cross-module work-order/request links.
- Scoped module permissions, user scope assignments, warehouse access and server-side authorization for sensitive stock and Engineering RPC workflows.
- Equipment QR deep links in the Stock Equipment module, mobile camera scanning, and an embedded Engineering workspace.
- Preventive-maintenance planning/completion, breakdown/WO records, operating-time history and reliability indicators.

Remaining integration and production gaps:
- Both Engineering and Stock Equipment QR labels now resolve through the same canonical equipment UUID deep link. The Engineering QR uses a compact centre logo and high error correction; the equipment page still enforces authentication and assigned scope.
- Engineering and Stock remain separate feature folders with legacy-derived components and stylesheets. The navigation/session is unified, but the design tokens and component layer still need consolidation.
- The end-to-end work-order → request → reservation/issue → consumption → closure workflow needs full authenticated role/scope, concurrency and idempotency tests. Existing ledger reconciliation is not a substitute for a complete live workflow test.
- JWT tests across the actual roles, units and company boundaries, Auth leaked-password protection, attachment/storage reconciliation, notification coverage, backup/restore and owner acceptance remain release gates.
- Historical source account UUIDs that do not map to active target Auth users must be invited/reassigned through the controlled user-management workflow; they must not be silently activated.
- The legacy Engineering backend is not deployed as a Worker. The target application reads/writes only the SOPHAL GMAO target; the original source repositories and databases remain protected read-only references.

Consequently, the current deployment is an integrated application with real target-side data and working cross-module capabilities, but it must not yet be labelled fully production-ready until the remaining release gates are passed.

## Next implementation sequence

1. Consolidate design tokens, shared components and responsive behavior across the already unified host shell and embedded feature modules.
2. Complete controlled target-user onboarding and re-assignment for historical memberships and scope records that reference legacy Auth UUIDs.
3. Close remaining workflow gaps: PM notifications/rescheduling, breakdown attachments, reservation/issue/return-to-consumption reconciliation and idempotent closure.
4. Add automated JWT-based tests for every operational role, unit/equipment scope and company boundary; enable leaked-password protection after Auth flow testing.
5. Reconcile attachment/Storage objects and run backup/restore, concurrency and end-to-end workflow acceptance tests.
6. Deploy the accepted main-branch build to Cloudflare and verify the exact deployed commit and live application behavior.
