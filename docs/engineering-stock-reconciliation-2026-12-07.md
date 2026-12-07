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

1. **Legacy personnel labels:** 48 assignment rows across 11 legacy labels still require an approved canonical management/site/service/department/unit mapping. The source labels remain unchanged. A label must not be mapped merely because its wording looks similar to a canonical service or unit.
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
