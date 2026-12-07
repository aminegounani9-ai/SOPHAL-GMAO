# Engineering ↔ Stock Pro reconciliation — 7 December 2026

## Scope and safety boundary

This review is against the live SOPHAL GMAO production database. The original Engineering repository and its source database, and the original Gestion Stock Pro repository and source database, remain read-only reference inputs. No operational rows were deleted, rewritten, merged, or assigned automatically during this review.

## Verified production relationships

| Area | Current rows | Verified condition |
|---|---:|---|
| Canonical equipment | 446 | All have a unit parent and site parent |
| Breakdowns / work orders | 1,000 | All have an equipment reference |
| Planned PM | 1,356 | 3 historical rows have no equipment reference |
| Completed PM | 1,331 | 3 historical rows have no equipment reference |
| Operating time | 2,598 | All have an equipment reference |
| Employee-to-unit legacy assignments | 244 | All have an employee reference |
| Stock Pro products | 42 | Present in the shared company catalogue |
| Engineering part references | 4 | All 4 still need a reviewed Stock Pro product mapping |
| Engineering machine-part links | 5 | Kept intact; do not infer product mapping from designation alone |
| Spare-part requests | 12 | 11 have a work-order reference; 1 does not |
| Engineering ↔ Stock work-order links | 1 | Existing link preserved |
| User scope assignments | 69 | Existing assignments preserved; no permissions granted automatically |

## Outstanding reconciliation

1. **Legacy personnel labels:** 48 assignment rows across 9 legacy labels still require an approved canonical management/site/service/department/unit mapping. The other labels match canonical organisation codes or names under the same normalization used by the staff lookup. The source labels remain unchanged. A label must not be mapped merely because its wording looks similar to a canonical service or unit.
2. **Engineering part references:** review the 4 Engineering references against the 42 Stock Pro products, then save explicit product IDs using the Engineering part-reference editor.
3. **Spare-part requests:** review the 11 requests carrying a work-order reference. A request is linkable only after its equipment/unit identity is confirmed against the breakdown/work order. The existing equipment-consistency guard must remain active.
4. **Historical PM:** the 6 PM rows without equipment IDs are retained as historical unit-level records until their source equipment identity is established.
5. **Compatibility duplicates:** no product/equipment compatibility rows were deduplicated in this review. Duplicate pairs need human review before any consolidation.

## Access and assignment rules

- Management and department scopes inherit only through their canonical organisation hierarchy.
- Site, service, department, unit, equipment, and warehouse assignments remain explicit, with parent/child access resolved by the scope helpers.
- Engineering personnel visibility remains gated by the `engPeople` module permission and an applicable view scope.
- No member was automatically granted `engPeople` or any other module permission.
- Admins must review legacy mappings and access changes before they are applied.

## Verification notes

The live production checks were read-only count and relationship checks on 7 December 2026. They confirmed the parent-link conditions in the table above. The unresolved rows are intentional review items, not data-cleanup failures; preserving their provenance is safer than manufacturing relationships.

## Next safe implementation steps

- Add an admin-only legacy-label mapping workflow with canonical target validation and audit history.
- Review and link the 4 Engineering part references to Stock Pro products.
- Reconcile the work-order requests with equipment identity checks.
- Resolve the 6 PM equipment identities from source evidence before adding equipment foreign keys.
- Review compatibility duplicates manually before considering any merge.


## Admin mapping workflow added — 7 December 2026

- Added `engineering_legacy_scope_mappings`, a company-scoped mapping table with owner/admin-only read/write RLS policies and validation that each target exists in the selected canonical organisation table.
- Added an admin-only reconciliation panel in User Management. It lists unresolved legacy labels, their source-row counts, and selectable canonical management/site/service/department/unit targets. The panel is multilingual and responsive.
- The panel saves an explicit mapping with creator/updater identity and timestamps. Removing a mapping deletes only that mapping row; it does not alter `effectif_unites`.
- Updated `list_engineering_assigned_staff` to honor an explicitly approved mapping only when the signed-in user's existing view permission covers the mapped canonical scope. A mapping does not grant a permission or expand the user's scope.
- Current review state: 244 source assignment rows; 9 unresolved labels covering 48 rows; 0 approved mappings saved. No source assignment rows were changed.
- New migration files: `20261207160000_create_engineering_legacy_scope_mappings.sql` and `20261207161000_apply_reviewed_legacy_scope_mappings_to_engineering_staff_lookup.sql`, with applied-SQL archives under `docs/migration-reconciliation/applied-sql/`.


## Work-order request reconciliation and Engineering part references — 7 December 2026

- Engineering references: 4 records and 5 machine-to-reference assignments. All 4 Engineering references currently have `product_id = NULL`. Their current labels/references are R220 / Resistance, Aaaaa / Roulement, 9999999 / Resistance, and NA / boulon (8M*40)mm. None is an exact, unambiguous match to the current Stock Pro product identifiers, so no product association was written. The Engineering UI already supports explicit, reviewed product selection when an authorised user edits a reference.
- Work-order requests: 11 requests contain a WO reference. The live audit found 1 exact equipment match (already linked), 4 equipment mismatches, 5 WO references with no matching Engineering breakdown, and 1 request with a matching WO but no equipment identity. No further historical request was linked.
- Added an Engineering-side reconciliation table showing request number, source WO, request equipment, matched WO/equipment, and a clear reconciliation status. The “Préparer la liaison” action appears only for a unique WO with both equipment IDs present and exactly equal. It only fills the existing manual link form; the user must still submit, and the secure database RPC validates permissions, WO, company and equipment again.
- No spare-part request, work order, Engineering part reference, Stock Pro product, or compatibility row was changed by this reconciliation work.


## Equipment compatibility correction and issue ledger — 7 December 2026

- Audited all 76 spare-part/equipment compatibility rows. 74 had an `equipment_id` inconsistent with their stored `equipment_tag`; 40 also had a mismatched `unit_id`.
- Verified that each of the five distinct equipment tags in these compatibility records resolves to exactly one active-company canonical `org_equipment` row. Updated only `equipment_id` and `unit_id` for the 74 mismatched rows using that exact unique tag match. Preserved all 76 compatibility rows, product links, quantities, references, duplicate pairs, descriptions and historical snapshots.
- Post-update verification: 76 rows checked, zero equipment ID mismatches and zero unit ID mismatches. No compatibility row was deleted or deduplicated.
- Engineering now reads Stock Pro stock movements whose `reference_type='spare_part_request'` and displays a read-only issue trace alongside each request item: WO, equipment, product, requested/approved/issued quantities and actual stock-out ledger quantity. The ledger quantity is aggregated from `adjustment_out` movements with the exact request ID and product ID.
- Current audit confirms the 9 fulfilled request items have exact equality between `issued_quantity` and Stock Pro movement totals (12 units total). Two approved requests remain unissued (0 stock-out); one submitted request has no WO reference and remains pending. No new issue was created and no stock balance was changed by this display feature.
