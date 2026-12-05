# SOPHAL GMAO — Module integration map

**Revision:** 5 December 2026  
**Scope:** unified SOPHAL SPA tenant in the production database `hjuidamnavreywfguhww`.  
**Data rule:** this document describes existing relationships; it does not create sample operations or alter operational records.

## 1. Shared foundation

- `companies` is the tenant boundary. Module queries and relationship records must remain scoped to the same `company_id`.
- `org_sites`, `org_units`, `org_services`, and `org_departments` provide the shared organization hierarchy.
- `org_equipment` is the single equipment identity used by Engineering and Warehouse. The unified navigation exposes one Equipment module; the embedded Engineering navigation hides its duplicate equipment screen.
- Equipment UUIDs, not equipment tag text alone, are the stable relationship key. Tags remain useful display/search values.
- `effectif` and `effectif_unites` are the Engineering personnel and unit-assignment sources. User authorization remains governed by Auth membership, module permissions, and assigned scope.

## 2. Engineering relationships

| From | Relationship | To | Purpose |
|---|---|---|---|
| `pannes.equipment_id` | FK (company + equipment) | `org_equipment.id` | Breakdown / work order belongs to a shared equipment record |
| `pm_programmees.equipment_id` | FK (company + equipment) | `org_equipment.id` | Planned PM belongs to the same equipment |
| `pm_realisees.id_pm_prog` | FK | `pm_programmees.id` | Execution is tied to its planned PM |
| `pm_realisees.equipment_id` | FK (company + equipment) | `org_equipment.id` | PM history retains equipment identity |
| `operating_time.equipment_id` | FK (company + equipment) | `org_equipment.id` | Operating hours and stops are attached to equipment |
| `engineering_part_refs.product_id` | FK | `products.id` | Engineering technical reference can resolve to the warehouse product |
| `machine_pieces.equipment_id` | FK (company + equipment) | `org_equipment.id` | Equipment-to-spare compatibility |
| `machine_pieces.piece_id` | FK | `engineering_part_refs.id` | Compatibility points to the Engineering part reference |
| `panne_pieces.panne_id` | FK | `pannes.id` | Parts consumed are recorded against a breakdown / WO |
| `panne_pieces.piece_id` | FK | `engineering_part_refs.id` | Consumed part resolves to the technical reference |

## 3. Engineering ↔ Warehouse request workflow

1. An Engineering user selects an existing WO and its equipment.
2. Engineering resolves the selected equipment through `org_equipment`, including its site, unit, service, and department context.
3. The selected technical/warehouse part resolves through the shared `products` identity and Engineering part reference.
4. Engineering calls `create_engineering_spare_part_request`. The database function validates the WO/company/equipment relationship, invokes the existing authorized stock-request workflow, and writes the request-to-WO link in the same transaction.
5. `engineering_stock_work_order_links` joins `pannes.id` to `spare_part_requests.id`. A failed request or link insertion rolls back the transaction.
6. The Warehouse Requests module remains responsible for its own request review and stock operations. Engineering reads the request status and link; it must not simulate a warehouse issue by writing stock movements directly.
7. When a part is actually used on a WO, `panne_pieces` records the consumption against the WO and technical part reference.

**Important:** the atomic RPC is the preferred path for creating a new request from Engineering. The manual legacy link form is retained only for linking an already-existing request; it must not be used to bypass Warehouse authorization or stock operations.

## 4. Warehouse relationships

- `products` is the shared product/part identity; `spare_part_details` holds warehouse-specific stock detail and context.
- `spare_part_details` relates products to warehouses, storage locations, equipment, and organizational scope (site/unit/service/department).
- `warehouses` and `storage_locations` represent physical storage structure.
- Stock movements and request workflows remain Warehouse-owned. Engineering consumes their request status through the explicit WO link rather than duplicating stock balances.

## 5. Cross-module navigation contract

- The Equipment navigation item opens the shared Equipment module for both business areas.
- Engineering's embedded navigation intentionally omits its internal equipment screen to avoid a second equipment-management entry point.
- Engineering → Warehouse handoff is the WO-linked spare-part request.
- Equipment → Warehouse handoff can preselect the equipment in the request workflow.
- QR scanning resolves an equipment or spare-part identity before presenting the relevant action; it must not create a new equipment or product record merely because a code was scanned.
- Projects, organization, users, permissions, and company settings use the same tenant and access-scope context.

## 6. Read-only integrity checks performed

On 5 December 2026, read-only SQL checks for the SOPHAL SPA tenant returned **zero orphan references** for:
- breakdowns pointing to missing equipment;
- planned PM pointing to missing equipment;
- stock requests pointing to missing equipment;
- Engineering links pointing to missing stock requests;
- Engineering links pointing to missing work orders.

Foreign-key metadata was also inspected for the relationships listed above. No schema change, data migration, record deletion, or sample record insertion was performed for this audit.

## 7. Release safeguards

- Keep the legacy Engineering and Gestion Stock Pro source databases unchanged.
- Do not restore removed commercial modules (Purchases, Sales, Expenses, Payments, Customers, Returns, Lots/Expiry, Suppliers, or the removed Articles UI).
- Preserve existing product/part tables that support maintenance and warehouse operations.
- Do not mark a stock request as issued or a part as consumed unless the corresponding Warehouse or Engineering operation has actually completed.
- Re-run integrity checks and CI after relationship code changes. A successful frontend build does not replace a real authenticated workflow test.
