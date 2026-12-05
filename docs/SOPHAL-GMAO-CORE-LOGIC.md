# SOPHAL GMAO — Core platform logic

**Decision:** SOPHAL GMAO is one purpose-built CMMS/GMAO platform. It is not two legacy applications joined by navigation, shared branding, or adapters. Engineering and warehouse capabilities are functional domains inside one product and one operating model.

## 1. Non-negotiable product rules

1. One application shell, one sign-in, one authenticated session, one user profile, one navigation system, one design system, one notification center, one search, one audit trail.
2. One authoritative SOPHAL GMAO Supabase database. No permanent dual-write, synchronization bridge, or separate runtime for an inherited application.
3. Every business object has one canonical identity and one authoritative owner.
4. Modules are workflows over shared domain records. A module must not create a second copy of an equipment, employee, part, work order, warehouse, or request.
5. A business action updates all affected records transactionally or through a durable, idempotent workflow.
6. Module visibility, action permissions, and data scope are separate authorization dimensions enforced by the backend/RLS, not just by hiding UI elements.
7. Preserve operational history, identifiers, auditability, and provenance. No destructive cleanup or guessed identity matching.

## 2. Canonical platform domains

| Domain | Canonical responsibility | Main records |
|---|---|---|
| Organization | Company, management, site, service, department, unit | companies, org_managements, org_sites, org_services, org_departments, org_units |
| Identity & workforce | One login identity optionally linked to one workforce/person record | auth.users, company_members, effectif |
| Access control | Membership role, module grants, organizational/data scopes | company_members, user_module_permissions, user_scope_assignments |
| Asset management | One equipment register, QR identity, technical profile and lifecycle | org_equipment |
| Maintenance | Breakdowns, work orders, PM, operating time and intervention history | pannes, pm_programmees, pm_realisees, operating_time |
| Parts catalogue | One stock item identity with technical specifications and compatibility | products, spare_part_details, engineering_part_refs, machine_pieces |
| Warehouse | Warehouses, storage locations, balances, movements, reservations and transfers | warehouses, storage_locations, stock_movements, spare_part_reservations, stock_transfers |
| Maintenance material workflow | WO-linked requests, issue, return and actual consumption | spare_part_requests, spare_part_request_items, engineering_stock_work_order_links, panne_pieces |
| Documents & compliance | SOPs, technical documents, revisions and approvals | sop and future document/version records |
| Projects & improvement | Projects, actions, tasks, milestones and risks | projects and project_* |
| Platform services | Notifications, audit, attachments, reporting and configuration | notifications, platform_audit_logs and shared services |

This is a domain map, not permission to rename, drop, or recreate live tables. Existing records and relationships must be inventoried before any schema refactor.

## 3. One person, one account, one assignment model

### Identity model
- Supabase Auth is the sole authentication identity.
- A company membership is the user's membership in SOPHAL GMAO and holds the company-level role/status.
- A workforce/person record represents an employee even when that employee has no login.
- An employee may be linked to an Auth user only through a verified stable identifier and reviewed mapping. Never match by name alone.
- No separate Engineering login, warehouse login, or duplicate profile.

### Authorization model
Authorization is evaluated in this order:
1. Is the authenticated account active and a member of this company?
2. Which company-level role applies?
3. Which modules may the user view?
4. Which actions are allowed inside each module (view, create, edit, delete, approve, issue, receive, transfer, inventory)?
5. Which organizational/data scopes apply (management, site, service, department, unit, equipment, warehouse)?
6. Does the specific record belong to the user's allowed company and scope?

The effective permission is the intersection of membership, module/action grant, and data scope. A module grant never expands data scope. A scope assignment never silently grants a module. Backend RPCs and RLS must apply the same rules.

### One canonical assignment surface
The target UI has one Users & Access workspace:
- employee/person profile and optional account link;
- one role assignment;
- multiple explicit organizational scopes;
- one module/action permission matrix;
- preview of modules and records visible to the user;
- assignment history and audit trail.

The intended canonical models are user_scope_assignments for scopes and user_module_permissions for module/action grants, subject to full schema/RLS audit. Legacy warehouse-specific assignment tables and effectif_unites must be reconciled only after explicit mapping, duplicate analysis, and authorization-equivalence tests. Do not remove them during the audit phase.

## 4. Module registry and visibility

The app must use one central module registry describing each module's stable key, label, route, group, icon, dependencies, active state, and supported actions.

Navigation is generated from that registry and effective permissions:
- no view permission = module is not shown and its endpoints remain inaccessible;
- view only = read-only experience;
- action permissions control relevant buttons and server commands;
- disabled/retired modules stay unavailable and are not reintroduced by importing old navigation;
- module dependencies never grant access to another module.

Module visibility is not a substitute for RLS. Direct API calls must also be denied when access is missing.

## 5. Shared workflows and transaction boundaries

### Equipment → maintenance → warehouse
1. Select one equipment record from the shared asset register.
2. Create a breakdown/work order referencing that exact equipment UUID and company.
3. PM plans, PM executions, operating time, breakdowns, documents, and history all reference the same equipment identity.
4. Create a part request from the WO with exact WO, equipment, requester, company, site/unit/service, part, quantity and priority references.
5. Warehouse reviews and reserves stock. Reservation does not decrement on-hand stock.
6. Physical issue creates the authoritative stock movement and issue record atomically.
7. Actual consumed/returned quantities and costs reconcile back to the WO.
8. WO closure checks required intervention data and material reconciliation.

### Stock integrity
- stock_movements is the authoritative stock ledger.
- No browser-side direct stock-balance writes.
- Receipt, issue, transfer, adjustment, reservation and release use authorized transactional commands.
- Every command is tenant-scoped, scope-checked, concurrency-safe and idempotent.
- A request, approval, or reservation is not a physical issue.
- No negative stock, duplicate issue, or silent quantity mismatch.

Each cross-module workflow defines its source record, target records, command/RPC, permissions, transaction boundary, notification, audit event, failure/retry behavior, and reconciliation query. UI refreshes alone are not integration.

## 6. Unified navigation and experience

- One SOPHAL GMAO dashboard with role- and scope-aware widgets.
- One sidebar and route system with functional groups, not legacy product identities.
- One global search over authorized equipment, work orders, PM, parts, requests, warehouses, people and documents.
- One notification center for assignments, approvals, overdue PM, breakdowns, reservations, low stock and failed workflows.
- One profile/settings area for language, theme, preferences and security.
- Desktop and mobile use the same records, workflows, permissions and audit trail.
- QR/barcode scans resolve canonical platform IDs, never display names alone.

## 7. Current audit findings

The target project currently has one Supabase database with 65 public tables and live operational records. The root app currently loads integrations/stock-pro/src/App.tsx through src/App.tsx; Engineering components are imported into that shell. This is not yet the fully domain-oriented application described above.

Useful canonical foundations already exist:
- companies is the tenant boundary;
- org_equipment is the shared equipment identity;
- products is the shared stock item identity;
- breakdown, PM and operating-time records reference shared equipment;
- engineering_stock_work_order_links explicitly connects a work order and a spare-part request.

The user/access model is not yet fully unified:
- company_members stores authenticated company membership;
- effectif stores workforce records;
- user_module_permissions stores module/action grants;
- user_scope_assignments stores user data scopes;
- effectif_unites, warehouse_user_access, warehouse_unit_assignments, and warehouse_service_assignments also carry assignment/access information.

These tables must be reconciled into one effective authorization model. Do not assume they contain equivalent rows or permissions.

## 8. Delivery sequence

### Phase A — Read-only architecture and security audit
Inventory every module, route, data fetch, write command, RPC, trigger, FK, RLS policy and permission check. Map person records to Auth only with verified identifiers. Compare assignment/access tables and calculate effective permissions for each current member. Identify duplicate business identities and cross-module relationships. Produce module and workflow matrices. No production writes or destructive changes.

### Phase B — Canonical domain foundation
Define typed domain entities, shared repositories/services, workflow commands, module registry and permission evaluator. Establish one shared session/context and one application shell. Define the canonical person/account relationship and one scope/action authorization contract. Keep compatibility adapters read-only during transition.

### Phase C — Safe schema convergence
Design additive, reversible migrations only after Phase A sign-off. Preserve IDs, row history, FKs, RLS and source provenance. Backfill only through explicit mappings with preflight counts and post-migration reconciliation. Keep legacy assignment tables until authorization parity is proven. No Auth account creation, role promotion, or permission broadening without explicit approval.

### Phase D — Module-by-module conversion
Convert each module to shared domain services and canonical records. Implement transactional workflows and common notifications/audit events. Remove duplicated UI/data logic only after replacement behavior is verified. Do not restore retired commercial modules.

### Phase E — Verification and release
Run typecheck, lint, production and preview builds. Test each role and scope, cross-company isolation, module visibility, CRUD/action permissions, workflow atomicity, idempotency, stock integrity and mobile behavior. Verify Cloudflare deployment commit and stages. Build success alone is not workflow acceptance.

## 9. Environment and data boundaries

- All work is confined to the SOPHAL GMAO repository and its designated target Supabase project.
- Original source repositories and source databases remain read-only and untouched.
- No data deletion, table drops, truncation, broad backfills, or guessed matching.
- No fabricated operational records.
- No production Auth/RLS/grant/function changes without preflight, reviewed migration and explicit approval.
- Cloudflare is the deployment target; do not deploy to Vercel.
- One product does not mean one giant table: use normalized relational tables with one canonical owner per domain.
