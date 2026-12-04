# Verified Schema Baseline

**Inspection date:** 2026-12-04  
**Method:** read-only PostgreSQL catalog inspection through the connected Supabase projects. No application rows were exported into this document. This is a structural snapshot; re-check it before implementation.

## 1. Engineering data model

The Engineering project uses a mixture of numeric and UUID primary keys, with several stable text UUID columns:

| Entity | Primary key | Useful identifiers / fields |
|---|---|---|
| `machines` | `id bigint` | `uuid text UNIQUE`, `tag text UNIQUE`, designation, unit, site, department |
| `pannes` | `id bigint` | `uuid text UNIQUE`, `wo text UNIQUE`, machine, unit, dates, downtime |
| `pm_programmees` | `id bigint` | `uuid text UNIQUE`, machine_tag, unit, frequency, planned date, `id_sop` |
| `pm_realisees` | `id bigint` | `uuid text UNIQUE`, `id_pm_prog`, machine_tag, technician, execution dates |
| `operating_time` | `id bigint` | `uuid text UNIQUE`, machine, date_jour, planned/run/stop hours |
| `effectif` | `id uuid` | matricule, username, role, service, site, active status |
| `effectif_unites` | `(effectif_id, unite)` | personnel-to-unit assignment |
| `pieces` | `id bigint` | reference, name, description |
| `machine_pieces` | `id bigint` | machine text, piece_id, reference, name |
| `panne_pieces` | `id bigint` | panne_id, piece_id, machine, WO, quantity, usage date |
| `sop` | `id bigint` | `uuid text UNIQUE`, code UNIQUE, title, version, machine, unit |
| `engineering_stock_access` | `engineering_user_id` | Engineering username, Stock Auth user UUID, company and permission fields |

### Verified foreign-key relationships

The public Engineering schema currently exposes these five FK relationships:

- `effectif_unites.effectif_id → effectif.id`
- `machine_pieces.piece_id → pieces.id`
- `panne_pieces.panne_id → pannes.id`
- `panne_pieces.piece_id → pieces.id`
- `pm_realisees.id_pm_prog → pm_programmees.id`

Important consequence: several relationships are represented by text labels rather than database-enforced foreign keys. Examples include machine references in breakdowns, PM plans and operating-time records; machine references in `machine_pieces`; and the `id_sop` reference in PM plans. These must be reconciled and validated before any automated sync. A matching tag or display name alone is not a safe identity key.

## 2. Gestion Stock Pro data model

Stock Pro is company-scoped and uses UUID identifiers for its main business entities.

| Entity | Verified structure / integration-relevant fields |
|---|---|
| `companies` | UUID id, name, slug, country, currency and branding settings |
| `company_members` | company_id, user_id (Supabase Auth identity), role and active status |
| `org_equipment` | UUID id, required company_id and site_id, optional unit/service/department, equipment_tag, name, manufacturer/model/serial, status |
| `products` | UUID id, company_id, SKU, barcode, name, unit and commercial stock parameters |
| `spare_part_details` | company_id, product_id, part_number, manufacturer_reference, equipment descriptors and technical attributes |
| `spare_part_equipment_compatibility` | company_id, product/equipment references, equipment_tag, equipment_id, unit_id and quantity-per-equipment |
| `stock_movements` | company_id, product_id, warehouse_id, movement_type, quantity, cost, reference and timestamp |
| `stock_balances` | view grouped by company, product and warehouse; quantity is derived from stock movements |
| `spare_part_requests` | company_id, request number, requester, work-order reference, equipment tag/id, status and organisational scope |
| `spare_part_request_items` | request, product, warehouse and requested/approved/issued quantities |
| `spare_part_reservations` | company, product, warehouse, quantity, reservation number and work-order reference |
| `warehouses` | UUID id, company_id, code/name and optional site/unit/service/department/equipment scope |

### Existing integration-ready fields

The Stock Pro `org_equipment` table already includes:

- `source_system`
- `source_equipment_uuid`
- `source_site`
- `source_unit`
- `source_group`
- `source_zone`
- `source_updated_at`

These fields provide a useful starting point for an Engineering-to-Stock Pro equipment cross-reference. Confirm their uniqueness rules, write paths and existing data before relying on them. The source identifier is text, so preserve the exact source UUID value and its originating system.

For spare parts, use the product UUID within its company plus `spare_part_details` attributes. Treat `reference`, `part_number`, `manufacturer_reference` and OEM references as reconciliation attributes, not guaranteed globally unique identifiers.

### Tenant boundaries and relationships

The Stock Pro schema contains company-scoped relationships, including composite foreign keys that pair `company_id` with entity IDs. Preserve those company-qualified relationships in every integration API and sync operation. Never resolve a product, equipment record, warehouse or request by UUID alone when the company context is required.

## 3. Identity model

- Stock Pro company memberships reference Supabase Auth user UUIDs.
- The Stock Pro database contains a private Engineering SSO identity mapping structure.
- Engineering also has an integration-access mapping structure.
- These are identity-linking mechanisms, not permission to copy passwords or password hashes.

The final identity design must reconcile both mappings, active status, company membership, module permissions and warehouse/unit scope on the server side.

## 4. Recommended cross-system mapping

| Engineering source | Stock Pro target | Mapping rule |
|---|---|---|
| `machines.uuid` | `org_equipment.source_equipment_uuid` | Pair with `source_system='engineering'`; verify company and site assignment |
| `machines.tag` | `org_equipment.equipment_tag` | Validation attribute; do not use alone as identity |
| `pieces` | `products` + `spare_part_details` | Reconcile reference, manufacturer and unit; preserve ambiguous matches |
| `machine_pieces` | `spare_part_equipment_compatibility` | Map both equipment and part IDs; verify quantity and compatibility semantics |
| `pannes.wo` | `spare_part_requests.work_order_reference` | Reference link only; do not equate a breakdown with a stock issue |
| `panne_pieces` | request items / stock movement references | Only link after confirming whether the historical record represents a requirement, reservation or actual issue |
| `effectif.id` | Stock Auth user UUID via identity mapping | Explicit administrator-reviewed identity link; never transfer credentials |

## 5. Implementation blockers and checks

1. Reconcile Engineering text-based machine references against machine UUIDs and tags.
2. Verify PM-to-SOP references; the current `id_sop` column is not protected by a declared FK.
3. Define how legacy Engineering spare-part rows map to company-scoped Stock Pro products.
4. Confirm whether historical `panne_pieces` rows represent actual consumption or only recorded parts.
5. Confirm uniqueness and lifecycle rules for the existing equipment source fields.
6. Validate all composite company-scoped foreign keys and RLS predicates before building sync writes.
7. Keep stock movements owned by Stock Pro; Engineering history must not create stock ledger entries without an approved issue workflow.

## 6. Safety boundary

This baseline documents structure, not a migration. It does not authorize schema changes, data movement, policy changes, account linking or production synchronization. All such work requires a reviewed implementation plan and explicit approval.
