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


## 8. Complete module relationship matrix

The following is the operational relationship contract across the modules present in the unified application. A relationship may be enforced by a database FK, by a composite company-scoped FK, or by application/RPC validation. Do not assume that a column name alone guarantees referential integrity.

### Organization, identity, access, and equipment
| Module / source | Related module / target | Relationship and expected behavior |
|---|---|---|
| Company workspace | All business tables | Every operational record is scoped to the same `company_id`; never join across tenants |
| Company members | Users / reporting hierarchy | `company_members.user_id` identifies the member; `reports_to_user_id` is the reporting manager |
| Organization | Sites → units → services → departments | Shared organizational context for equipment, stock, warehouse, and project filtering |
| Equipment | Engineering / Warehouse / Projects | `org_equipment.id` is the canonical equipment identity; tags are display/search only |
| User module permissions | All modules | Module-level view/create/edit/delete/approve/issue/receive/transfer/inventory permissions |
| User scope assignments | Organization / Projects / operational modules | User access is constrained to assigned site/unit/service/department/project scope |
| Warehouse user access | Warehouses | Per-user warehouse visibility and issue rights |
| Warehouse unit/service assignments | Organization / Warehouses | Determines which organizational scopes a warehouse serves |

### Engineering
| Source | Target | Relationship |
|---|---|---|
| Breakdowns / work orders (`pannes`) | Equipment | Company-scoped equipment identity |
| PM planned (`pm_programmees`) | Equipment | Planned work is equipment-specific |
| PM completed (`pm_realisees`) | Planned PM + equipment | Execution retains both planned-PM and equipment references |
| Operating Time | Equipment | Run/stop time is attached to canonical equipment |
| Engineering part references | Products | Optional technical reference to a warehouse product |
| Machine-parts compatibility | Equipment + Engineering part reference | Approved technical compatibility |
| Breakdown parts (`panne_pieces`) | WO + Engineering part reference | Actual part consumption against the work order |
| WO-linked stock request | Stock request | Atomic request creation and WO link; warehouse remains owner of approval and issue |

### Warehouse and inventory lifecycle
| Source | Target | Relationship and expected behavior |
|---|---|---|
| Product | Product category | Category classification; one product identity shared by stock and Engineering |
| Spare-part details | Product + warehouse + storage location + equipment + organization | Technical and physical stock context for a product |
| Storage location | Warehouse + optional parent location | Location hierarchy inside one warehouse |
| Stock movement | Product + warehouse + optional location | Ledger event; stock balances must be derived from movements/authoritative stock logic |
| Stock request | Request items | Header and one-or-more requested product lines |
| Request item | Product + optional warehouse | Requested/approved/issued quantities are tracked per line |
| Reservation | Product + warehouse | Holds stock for a request/work order context; must not be treated as an issue |
| Stock transfer | Source warehouse + destination warehouse | Transfer header and approval/dispatch/receipt lifecycle |
| Transfer items | Transfer + product | Product quantities and received quantities for each transfer |
| Inventory count | Warehouse | Inventory session scoped to a warehouse |
| Inventory count items | Count + product | Expected, counted, and difference quantities |
| Serial numbers | Product + warehouse + optional location | Traceability for serialized stock |
| Repair cycle | Product | Repairable spare lifecycle and repair cost/status |
| Spare/equipment compatibility | Product + equipment | Warehouse-side compatibility searchable from equipment and spare part |
| Spare/unit assignment | Product + unit | Unit-level product availability / assignment |

### Projects and execution tracking
| Source | Target | Relationship |
|---|---|---|
| Projects | Organization + optional equipment | Project can be scoped to site, service, department, unit, management, and equipment |
| Project tasks | Project + optional parent task | Task belongs to a project and may be nested |
| Task dependencies | Task + prerequisite task | Dependency graph within the same project |
| Task assignees | Project task + user | Multiple assigned users and roles |
| Task comments | Project task + user | Discussion on a task |
| Project activity | Project + optional task + actor | Timeline/audit context for project changes |
| Milestones | Project + owner | Deliverables and progress checkpoints |
| Risks | Project + risk owner | Risk assessment and mitigation |
| Issues | Project + assignee | Issue tracking and resolution |
| Documents | Project + uploader | Project document metadata and external link |
| Meetings | Project + creator | Agenda, minutes, decisions, and action items |
| Change requests | Project + requester/approver | Controlled project scope/change workflow |

### Notifications and platform governance
| Source | Target | Relationship |
|---|---|---|
| Notifications | Recipient + optional entity | Notification opens the related request, WO, project, or other record by entity type/id |
| Audit logs / security events / app errors | Actor and relevant entity/context | Governance and troubleshooting; never use as an operational stock ledger |
| Push subscriptions | User/device | Delivery endpoint for the signed-in user's notifications |

## 9. Read-only relationship integrity verification (5 December 2026)

A read-only audit on the unified production tenant checked 20 high-value joins across project execution, warehouse, inventory, and Engineering handoffs. All returned **0 orphan records**:
- Project tasks → projects; nested tasks → parent tasks.
- Task dependencies → both task endpoints; task assignees/comments → tasks.
- Project activity → project and optional task.
- Request items → request header, product, and optional warehouse.
- Products → product categories.
- Spare-part details → product and optional warehouse.
- Stock movements → product and warehouse.
- Transfer items → transfer header.
- Inventory count items → count header and product.
- Storage locations → warehouse.

This is a data-integrity result for the checked rows, not proof that every relationship is protected by a database FK or that every authenticated workflow has passed end-to-end testing. Several operational links are currently represented by columns and application logic rather than declared FK constraints. They should be strengthened only after checking existing data, delete/update behavior, RLS, and all write paths. No FK or schema changes were applied during this audit.

## 10. End-to-end workflow contract and remaining verification

1. **Equipment → Engineering:** equipment detail opens its breakdown history, PM plan/history, operating time, compatible spares, and equipment-linked SOP context using the same equipment UUID.
2. **Equipment / QR → Warehouse:** scanning resolves an existing equipment or product; the request form receives the selected context once and clears the navigation context after applying it.
3. **WO → Warehouse request:** create request through the atomic Engineering RPC; request header/items and WO link must commit or roll back together.
4. **Request → reservation → issue:** approval and reservation do not reduce physical stock; only the authorized issue operation creates the corresponding stock movement and updates issued quantities.
5. **Warehouse → transfer → destination:** dispatch and receipt are distinct transitions; destination stock is recognized only on receipt.
6. **Warehouse → inventory → adjustment:** count captures expected vs counted quantity; an approved difference is reconciled through a stock movement, not by silently overwriting history.
7. **Spare → repair → return:** repair cycle tracks dispatch/repair/return; stock availability changes only through the relevant warehouse movement.
8. **Project → tasks → issues/risks/milestones/documents/meetings/change requests:** all child records remain within the same company and project; project activity provides the timeline.
9. **Any operational event → notification:** notifications deep-link to the source entity, while authorization is rechecked when the destination module opens.
10. **All modules → permissions and scope:** navigation visibility is not authorization; every read/write path must enforce company membership, module permission, warehouse access, and organizational scope.

**Not yet certified:** real-user end-to-end tests for each role and each state transition (request approval/issue, transfer dispatch/receipt, inventory approval/adjustment, repair return, project workflow, and mobile camera scanning). CI/build and SQL orphan checks do not replace those tests.


## 11. Database relationship hardening — 5 December 2026

Following the initial audit, the production schema was strengthened with three additive migrations:
- `20261205130000_enforce_company_scoped_warehouse_engineering_links.sql`
- `20261205133000_enforce_company_scoped_organization_project_links.sql`
- `20261205140000_enforce_company_tenant_roots.sql`
- `20261205143000_enforce_remaining_warehouse_catalog_links.sql`

The migrations add and validate company-scoped foreign keys for:
- Warehouse request headers and lines, product references, warehouses, locations, reservations, stock movements, transfer headers/lines, inventory headers/lines, serial numbers, spare-part repair cycles, compatibility records, and warehouse-to-unit/service/user assignments.
- Engineering part references, equipment compatibility, breakdown-to-request links, and spare-part detail links.
- Shared equipment, sites, units, services, departments, managements, and warehouse organizational scope.
- Projects, tasks, task parents, task dependencies, assignees, comments, activity, RACI, project teams, issues, risks, milestones, documents, meetings, and change requests.
- Company tenancy root: every public base table with a `company_id` column that did not already reference `companies.id` now has a validated company FK.

**Post-migration database verification:** 178 foreign-key constraints are present in the public schema; 0 are unvalidated. 62 FK constraints explicitly bind `company_id` to the company root. All added relationship constraints were validated against existing rows. The `stock_balances` object is a read-only database view, not a base table, so its product/warehouse relationships are inherited from the stock ledger and cannot be given table FK constraints.

### Data correction performed
One compatibility row for equipment tag `STR-0010` had a null `equipment_id` despite carrying the exact equipment tag, name, and model. A unique same-company match was verified in `org_equipment`; the row was linked to that existing equipment UUID and its existing unit UUID. No equipment or spare-part record was created or deleted.

### Remaining intentional polymorphic / identity references
Not every `*_id` field should become a conventional FK:
- `stock_movements.reference_id` and `notifications.entity_id` are polymorphic references whose target table depends on the event/entity type.
- `user_scope_assignments.scope_id` points to one of several scope tables depending on `scope_type`.
- User identity columns in memberships, approvals, project assignments, audit events, and permissions refer to Supabase Auth users. They were not force-constrained because the target project still has staged memberships and only the active owner Auth account; adding Auth FKs before account provisioning could invalidate legitimate staged access records.
- Text identifiers such as work-order reference strings remain business references; the stable WO link is `engineering_stock_work_order_links`.

These remaining links require application-level validation, role/scope checks, and authenticated workflow tests. Do not infer that they are all fully certified from the FK count alone.

## 12. Release and workflow verification status

- SQL migrations applied successfully to the unified production database.
- All new FKs validated; no FK remains `NOT VALID`.
- No operational tables or records were deleted.
- No removed commercial UI modules were restored.
- No legacy source database was modified.
- End-to-end browser testing with separate technician, supervisor, warehouse, and manager accounts remains a release gate, particularly for approval/issue, transfer dispatch/receipt, inventory adjustment, project task assignment, and mobile QR scanning.


## 13. Final tenant-root coverage check

A catalog-driven post-migration check confirms that **all 62 public base tables containing `company_id` now have a foreign key to `companies.id`** (62/62). The public schema currently has **178 foreign-key constraints, with 0 unvalidated**. This covers the shared company boundary across all current operational and governance modules, including company memberships, Engineering, organization, Warehouse, Projects, notifications, user permissions, audit/telemetry, and push subscriptions.

The tenant-root check validates that each referenced company exists. It does not by itself authorize a user to access that company; active membership, RLS, module permissions, warehouse access, and scope assignments remain independently required.


## 14. Cross-module data and UI verification — 5 December 2026

### Shared equipment and maintenance references

A read-only production check confirms:
- 446 shared equipment records currently have both `status = 'active'` and `is_active = true`.
- Existing breakdown records have no missing `equipment_id`, no dangling equipment UUID, and no mismatch between the stored breakdown machine tag and the linked equipment tag.
- Operating Time records have no missing equipment UUID.
- The equipment compatibility table has no missing or dangling equipment UUID after the earlier verified `STR-0010` correction.

### Existing unresolved historical links — intentionally not auto-filled

- 3 planned PM rows and 3 completed PM rows still have a null `equipment_id`. All six carry the historical tag `MLF-0003` / unit `U5`, but the current shared equipment master contains no exact `MLF-0003` tag match. These records were not attached to a different machine by guesswork.
- 1 existing spare-part request has a valid unit assignment but no equipment UUID and no equipment tag. It remains a unit-level request; no equipment was inferred.
- These records need a verified source mapping before any data correction. No rows were changed in this check.

### Live request and stock-ledger snapshot

At the time of verification, the request statuses present were 1 `submitted`, 1 `approved`, and 9 `fulfilled`. The existing movement ledger contained 1 `adjustment_in`, 9 `adjustment_out`, and 5 `opening` rows. This confirms the currently used ledger vocabulary; it is not evidence that every request state transition has passed a real-user end-to-end test.

### Dashboard authorization consistency

Commit `4186aa92e761f76b5a4b386d43feb771c13d0d41` updates `src/SophalDashboard.tsx` so KPI cards, maintenance shortcuts, stock navigation and quick actions are filtered against the same `visibleModuleIds` list as the module directory. This prevents dashboard shortcuts from navigating to modules hidden by the user's effective module visibility. Database RLS and RPC authorization remain the actual security boundary.

### Visual system review

- The unified Stock Pro shell uses the SOPHAL GMAO visual tokens and the shared light/dark theme classes.
- Engineering is embedded inside the unified shell; its internal standalone navigation is hidden while the host navigation remains the single navigation source.
- Engineering CSS includes tablet and phone breakpoints; the Stock Pro mobile assistant keeps equipment QR and spare-part barcode scanning in the same workflow.
- Cloudflare Pages build and deploy were both confirmed successful for commit `963a5aed0c91d7df2a9d5af5beab165a6abbef79` (deployment `1c00e164-055f-430a-939a-5d19afa02d38`). Authenticated browser and role-based workflow testing remains outstanding.

### Remaining release gates

- Verify the six `MLF-0003` PM rows against an authoritative equipment source before linking them.
- Keep the one unit-level request unlinked unless its originating WO/equipment is confirmed.
- Run authenticated browser tests with actual technician, supervisor, warehouse and manager accounts for request approval/partial issue/full issue, transfers, inventory, repairs, QR scanning and theme contrast.
- Confirm the new commit's CI and Cloudflare Pages deployment before treating it as production release.


## 15. Stock-ledger integrity hardening — 5 December 2026

### Negative-stock guard

Migration `20261205153000_prevent_negative_stock_movements.sql` installs a single `BEFORE INSERT OR UPDATE` guard on `public.stock_movements`.
- Rejects null, zero and negative movement quantities.
- For outgoing types (`sale`, `return_out`, `transfer_out`, `adjustment_out`), locks the matching product row before calculating the warehouse balance.
- Rejects any movement that would take that product/warehouse balance below zero.
- Covers direct ledger writes and RPC-based workflows, including concurrent outgoing transactions.
- Replaces the earlier insert-only trigger with the stronger insert/update trigger; the audit trigger remains enabled.

The migration was applied to the connected Supabase project. A rollback-safe test attempted to withdraw 63 units where the verified available balance was 62; PostgreSQL rejected it with the expected check-violation. No test movement was retained.

### Stock and cross-module consistency checks

A read-only integrity sweep returned zero rows for:
- Negative current stock balances.
- Non-positive movement quantities.
- Movements whose product or warehouse is missing or belongs to another company.
- Spare-part request lines whose request header is missing or belongs to another company.
- Transfer and inventory lines with missing/mismatched headers.
- Transfers whose source and destination are the same warehouse.
- Received quantities greater than dispatched quantities.
- Issued quantities greater than approved quantities.
- Transfer, spare-part-request and inventory movement references pointing to missing source records.
- Duplicate equipment tags, product SKUs or product barcodes within a company.
- Spare-part requests whose equipment tag conflicts with the linked shared equipment record.
- Orphaned or duplicate Engineering breakdown-to-stock request links.

No operational records were inserted, deleted or rewritten during these checks.

### Release

The stock guard is included in commit `091d4878e68797c2c17d67e95bf657c255dcd50`, deployed to Cloudflare Pages with all stages successful. Authenticated multi-role browser testing remains a separate acceptance step.

## 16. QR / barcode parser alignment — 5 December 2026

- The main application scanner and Mobile Warehouse scanner now accept the same identifier families from URL query strings and JSON payloads: equipment UUID/tag, product UUID/SKU, barcode, part number, and manufacturer reference.
- URL path identifiers are also considered, while resolution remains constrained to the signed-in company's existing equipment/product records.
- A scan only selects an existing identity; it does not create equipment, products, requests, or stock movements.
- Source-level review confirms both scanner paths resolve equipment through `org_equipment` and spare parts through the shared `products` identity. Physical camera and authenticated role tests on Android still need a real device/session.

## 17. Unified GMAO workspace and KPI integration — 5 December 2026

### Canonical data model decision

- Keep Supabase PostgreSQL as the system of record. This application needs relational integrity, company-level isolation, transactional stock movements, row-level security, and atomic workflow RPCs; replacing it with a non-relational store would make WO/request/stock synchronization harder and create a second source of truth.
- `org_equipment` remains the canonical equipment identity shared by Engineering, equipment QR, breakdowns, PM, operating time, spare-part compatibility, and warehouse requests.
- `products` remains the canonical spare-part / stock item identity. `spare_part_details` is its technical extension, not a second stock catalogue.
- `pannes` is the current Engineering work-order/breakdown record; `spare_part_requests` and `spare_part_request_items` hold the request and its lines; `engineering_stock_work_order_links` links the Engineering WO to the stock request; `stock_movements` remains the immutable movement ledger.
- The request-to-stock lifecycle remains: WO → request with one or more lines → approval/reservation → physical issue → stock movement. Request creation alone must never reduce stock.

### Current UI integration delivered

- Disambiguated the spare-part technical detail embed with the explicit composite FK `fk_spare_details_company_product`; this prevents PostgREST from guessing between the composite same-company relationship and the legacy single-column product FK.
- The main operational dashboard now includes an estimated issued-parts maintenance cost alongside the stock overview.
- The Engineering reliability dashboard now includes issued quantity and estimated issued-parts cost, formatted in the company's configured currency. The estimate uses issued quantities × current product purchase price; it is not historical accounting cost because existing spare-part issue movements currently have null `unit_cost` values. Labour cost is not calculated because no validated labour-rate source is currently linked.
- Engineering personnel is presented inside the single Users & Assignments workspace instead of a second top-level navigation entry. The underlying personnel directory (`effectif`) and authenticated company memberships (`company_members`) remain separate records pending safe identity matching; no automatic account linking or Auth provisioning is performed.
- Mobile Warehouse Assistant now exposes field shortcuts for breakdown/WO, PM, operating time, WO-linked store request, Engineering KPI, equipment, breakdown history, technical parts references, and SOP. Field mobile navigation permits these Engineering pages without forcing the user back to the assistant home.

### Database / security boundary

- No table, Auth account, role, RLS policy, or operational row was changed by this UI integration pass.
- Existing SECURITY DEFINER RPCs remain in place pending individual body and authorization review; they are workflow-critical and must not be blanket-revoked based only on a generic advisor warning.
- The duplicate relationship is handled by an explicit PostgREST FK hint; no FK was dropped and no existing records were rewritten.
- Full browser testing with real Engineering/warehouse roles, including mobile camera permission and end-to-end WO → request → issue, remains required before calling the whole workflow fully verified.
- The Engineering reliability dashboard also ranks the ten equipment records with the most breakdowns, including open failures and accumulated downtime, to support repeat-failure analysis.


## 9. Canonical IAM V2 schema — supersedes legacy identity references above

The IAM reconstruction completed on 11 December 2026. For current implementation, the following names supersede legacy names in earlier sections of this document:

| Domain | Canonical tables | Relationship |
|---|---|---|
| Authentication | \`auth.users\` | Supabase-managed immutable login identity; never deleted or recreated as part of organization changes |
| Company membership | \`company_members\` | Company membership, active/inactive state and user UUID |
| User profile | \`iam_user_profiles\` | One company-scoped application profile per Auth user |
| Personnel | \`iam_personnel\` | Workforce dossier; may exist without an Auth account |
| Optional account link | \`iam_user_personnel_links\` | Verified one-to-one link between a company member and a Personnel dossier |
| Organization | \`iam_org_nodes\` | Canonical hierarchy node types: direction, site, department, service, unit and team; parent/location references are company-scoped |
| Roles | \`iam_roles\`, \`iam_user_roles\` | System/custom role catalogue and user role assignments |
| Permissions | \`iam_role_permissions\`, \`iam_user_permissions\` | Module/action allow/deny rules, optionally scoped to an organization node |
| Assignments | \`iam_assignments\` | Independent user or Personnel assignments to organization nodes; starts empty after migration |
| Reporting hierarchy | \`iam_reporting_lines\` | User/Personnel subject and user/Personnel manager, with cycle and temporal-overlap validation |
| Personnel qualifications | \`iam_competency_catalog\`, \`iam_personnel_competency_assessments\`, \`iam_personnel_development_records\` | Competency assessments, training and qualification records |
| History | \`iam_activity_history\`, \`iam_personnel_history\` | Auditable user/organization actions and Personnel lifecycle history |

Equipment, projects, warehouses, spare-part details and requests retain their own business tables and data. Their organization references are validated against \`iam_org_nodes\`; \`org_equipment\` remains the canonical equipment register and is not an IAM organization table.

The pre-migration organization, personnel, assignment and permission tables are preserved only in restricted private snapshots for rollback/audit. They are not live application sources. No old assignments were re-imported: \`iam_assignments\` and \`iam_reporting_lines\` remain empty until manually configured by the Owner.

RLS is enforced on the IAM tables using the IAM permission helpers. The Owner has global company scope; other users need explicit module/action permission and explicit organization assignment. A module grant does not create an assignment, and an assignment does not create a module grant.
