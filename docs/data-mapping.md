# Data Mapping and Ownership

## 1. Mapping principles
1. Preserve source records and source identifiers.
2. Do not merge records based only on matching names or labels.
3. Use explicit cross-reference identifiers for records represented in both systems.
4. Make synchronization idempotent and auditable.
5. Treat unresolved matches as exceptions for review, not automatic merges.
6. Confirm exact columns, data types, constraints and row-level security from live schemas before writing migrations or sync code.

## 2. Domain ownership

| Domain / entity | Initial system of record | Integration approach |
|---|---|---|
| Equipment technical master | Engineering | Publish approved equipment references to Stock Pro using stable cross-reference IDs |
| Equipment organisation and warehouse scope | Stock Pro | Maintain company/site/unit/warehouse relationships in Stock Pro |
| Breakdowns and failure history | Engineering | Keep native; link to equipment through cross-reference |
| Preventive maintenance plans | Engineering | Keep native |
| PM execution and history | Engineering | Keep native |
| Operating time | Engineering | Keep native |
| Employee/technician technical records | Engineering, subject to identity review | Map to authenticated identities; do not expose password material |
| Spare-part commercial/catalogue records | Stock Pro | Use controlled references to Engineering spare-part records |
| Equipment-to-spare-part compatibility | Reconcile both systems | Preserve source relationships and approve conflicts |
| Stock balances, lots and serial numbers | Stock Pro | Keep native |
| Stock movements | Stock Pro | Keep native |
| Requests and reservations | Stock Pro | Keep native |
| Transfers and warehouse assignments | Stock Pro | Keep native |
| Suppliers and purchasing | Stock Pro | Keep native |
| Inventory counts and returns | Stock Pro | Keep native |
| SOP documents and maintenance procedures | Engineering | Link from unified interface with existing access controls |
| Projects and project tracking | Stock Pro | Keep native unless a later decision is approved |

This is a starting ownership proposal. Conflicting live workflows must be documented and resolved before implementation.

## 3. Cross-system reference model
For every synchronized entity, maintain a mapping record conceptually containing:

| Attribute | Purpose |
|---|---|
| source_system | Identifies Engineering or Stock Pro |
| source_record_id | Original primary key in the source system |
| canonical_record_id | Stable identifier used by the integration layer |
| target_record_id | Matching record identifier in the other system, when present |
| sync_status | pending, synced, conflict, failed or disabled |
| last_synced_at | Last successful synchronization timestamp |
| last_error_code | Safe diagnostic code; no secrets or personal data |
| idempotency_key | Prevents duplicate processing of the same event |

The final physical schema, constraints and retention policy require a separately reviewed migration proposal.

## 4. Equipment mapping
Candidate relationship: Engineering machines → Stock Pro org_equipment.
- Match using a stable source UUID or explicit cross-reference.
- Treat equipment tag, serial number, site, unit and description as validation attributes, not sole identity keys.
- Preserve equipment that has no counterpart in the other system.
- Send ambiguous matches to a reconciliation queue.

Potential mapping attributes to validate: equipment tag/reference, designation, description, site, unit, service, department, manufacturer, model, serial number and lifecycle status.

## 5. Spare-part mapping
Candidate relationship: Engineering pieces → Stock Pro products and/or spare_part_details.
- Candidate matching attributes include part number, manufacturer reference, designation and unit of measure.
- Do not merge different parts because their descriptions look similar.
- Preserve alternative references, manufacturer details and unit conversions.
- Map machine/part relationships to Stock Pro compatibility only after their semantics are verified.

## 6. Maintenance event mapping
The following remain Engineering-owned initially: pannes, pm_programmees, pm_realisees and operating_time.
They may reference Stock Pro equipment and spare-part records through cross-reference identifiers. A breakdown spare-part requirement is not proof of a stock issue or movement. A stock movement must be created only by the authorized Stock Pro workflow and retain its own transaction identity.

## 7. Identity mapping
Identity mapping must be explicit and server-side. Candidate fields include Engineering personnel identifier, Stock Pro Supabase Auth user UUID, active/inactive status, company and organizational scope, module permissions and warehouse access assignments.

Do not synchronize passwords or password hashes. Do not grant permissions based solely on a role name supplied by the browser. Duplicate, inactive and unmatched accounts require administrative reconciliation.

## 8. Synchronization behaviour
- Upsert by a stable idempotency key.
- Record source and target identifiers.
- Retry transient failures with bounded backoff.
- Send permanent validation failures to an exception queue.
- Never delete source records as a side effect of sync.
- Do not silently overwrite conflicting business values.
- Log actor/service identity, operation, timestamp and outcome.
- Provide controlled reprocessing.

## 9. Pre-implementation schema validation
1. Export table and column metadata from both projects.
2. Record primary keys, foreign keys, unique constraints, indexes and enum values.
3. Inspect RLS policies, grants, triggers, views and RPC/function signatures.
4. Confirm nullability, defaults, timestamp semantics and soft-delete conventions.
5. Profile duplicates and orphan references without changing data.
6. Produce a reviewed field-by-field mapping and migration plan.
