# SOPHAL GMAO Controlled Migration Runbook

**Status:** Preparation only — no operational rows have been migrated.
**Target:** `hjuidamnavreywfguhww` (SOPHAL-GMAO, PostgreSQL 17)
**Sources:** Engineering `ceetfduiikmnbahpmxbp`; Gestion Stock Pro `kguywkmfiddztkpotmbo`.

## Authorization and preservation
The owner authorized the transfer and target configuration. Keep both source projects unchanged. Never copy password hashes, access tokens, service-role keys, or active sessions. Recreate user access with verified identity mapping and invitation/password-reset flows. Do not cut over production until acceptance tests pass and the owner approves.

## Canonical ownership
- Engineering owns machines' maintenance history: breakdowns, PM plans/execution, operating time, SOP references, employee directory and unit assignments.
- Stock Pro owns companies, memberships, warehouses, locations, products, spare-part technical details, compatibility, purchasing, stock movements, reservations, requests, inventory and stock balances.
- Stock balances are derived from stock movements; do not migrate balances as independent truth if movements are available.
- Do not import the embedded `stock_pro` or `stock_pro_private` copies from Engineering as a second stock ledger.

## Required inputs
Use a controlled export/restore workflow from the two source databases. Export schema, data and Storage object manifests separately. Exclude credentials and password hashes. Keep exports in a restricted, encrypted workspace; do not upload secrets to GitHub or paste credentials into chat.

The connected administration tools can inspect and alter SQL schema, but do not provide a secure bulk database dump/restore or Storage binary transfer operation. Therefore data migration cannot be completed by SQL catalog access alone.

## Ordered migration
1. Freeze source writes during the final snapshot window, or record a consistent snapshot timestamp and a later delta plan.
2. Capture exact row counts, table definitions, constraints, indexes, triggers, policies, sequences, extensions and Storage bucket/object manifests from both sources.
3. Apply reviewed target schema and extensions; do not blindly replay source-specific ownership, grants, auth internals or duplicate stock schemas.
4. Load canonical Stock Pro business data into the target in FK dependency order, preserving UUIDs and company scope.
5. Load Engineering maintenance data, preserving numeric IDs and stable UUID text values. Restore sequences after inserts.
6. Reconcile Engineering `machines.uuid` to Stock Pro `org_equipment.source_equipment_uuid` with `source_system='engineering'`; verify company/site/unit. Never match on tag or display name alone.
7. Reconcile Engineering `pieces` to company-scoped Stock Pro `products` and `spare_part_details`; unresolved/ambiguous matches remain explicitly unmapped.
8. Map `machine_pieces` to compatibility records. Link `pannes.wo` to stock requests only as a reference. Do not create stock issues from `panne_pieces` unless evidence proves actual issue/consumption.
9. Reconcile employee records and Auth identities using verified email/matricule and administrator review. Rebuild roles, module permissions, unit scope and warehouse scope; no username-only identity matching.
10. Transfer Storage objects separately, preserving bucket/path/content type and verifying object checksums.
11. Rebuild secure RLS policies and server-side authorization for the unified app. Test anon, authenticated, cross-company, cross-site, cross-unit and warehouse access.
12. Run acceptance checks and produce a signed migration report before cutover.

## Acceptance criteria
- Exact source/target row counts by table, with documented exclusions.
- Zero unresolved FK violations; all sequences greater than their maximum inserted IDs.
- Stock movement totals reconcile by company/product/warehouse and derived stock balances match.
- PM planned/completed counts, breakdown history and operating-time totals reconcile.
- Equipment and spare-part crosswalks have explicit matched/unmatched/ambiguous counts.
- Every enabled user has a verified identity, role and scoped access; no credential hashes copied.
- Storage object counts and checksums match.
- RLS tests prove tenant isolation and least privilege.
- End-to-end test: Work Order → spare-part request → reservation → issue → consumption/cost traceability.
- Backup and rollback plan verified. Production cutover requires explicit owner approval.

## Current verification snapshot (2026-12-04)
- Target project reported ACTIVE_HEALTHY on PostgreSQL 17; Security and Health advisor results were empty at last check.
- Engineering source advisor findings included RLS-enabled tables without policies in non-public schemas, SECURITY DEFINER views, mutable function search paths, publicly executable SECURITY DEFINER functions and anonymous-role policies. These are source findings and are not authorization to alter the source project. Review and remediate equivalent behavior in the target design.
- Stock Pro source requires a fresh advisor and policy review during schema extraction.
- Earlier table counts are estimates only; capture exact counts during export.

## Current blocker
No row-level data export, Auth identity export, or Storage binary manifest has been supplied, and the connected tools do not expose bulk dump/restore. Consequently, target operational tables and data remain unpopulated. Do not represent this preparation as a completed migration.
