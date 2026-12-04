# SOPHAL GMAO Controlled Migration Runbook

**Status:** Partial integration dataset present in the target; full source reconciliation and production cutover are not accepted.
**Target:** `hjuidamnavreywfguhww` (SOPHAL-GMAO, PostgreSQL 17)
**Sources:** Engineering `ceetfduiikmnbahpmxbp`; Gestion Stock Pro `kguywkmfiddztkpotmbo`.

## Authorization and preservation
The owner authorized the transfer and target configuration. Keep both source projects unchanged. Never copy password hashes, access tokens, service-role keys, or active sessions. Recreate user access with verified identity mapping and invitation/password-reset flows. Do not cut over production until acceptance tests pass and the owner approves.

## Canonical ownership
- Engineering owns machines' maintenance history: breakdowns, PM plans/execution, operating time, SOP references, employee directory and unit assignments.
- Stock Pro owns companies, memberships, warehouses, locations, products, spare-part technical details, compatibility, stock movements, reservations, requests, inventory and stock balances.
- Achats, Ventes, Dépenses, Paiements, Clients, Retours, Lots & péremption and Fournisseurs are retired from the active target.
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

Target project: `hjuidamnavreywfguhww`, PostgreSQL 17, ACTIVE_HEALTHY.

Verified target counts:
- `org_equipment`: 446 canonical equipment records.
- `pannes`: 999 breakdown / WO records.
- `pm_programmees`: 1,356 planned PM records.
- `pm_realisees`: 1,331 completed PM records.
- `operating_time`: 2,598 operating-time records.
- `spare_part_details`: 41 spare-part detail records.
- `stock_movements`: 15 stock movements.
- `stock_balances`: 6 derived stock-balance rows.

Canonical equipment linking applied on the target:
- Added nullable `equipment_id` references, composite company-scoped foreign keys and indexes to `pannes`, `pm_programmees`, `pm_realisees`, `operating_time`, `machine_pieces` and `panne_pieces`.
- Exact tag matching linked 999/999 breakdowns, 1,353/1,356 planned PM, 1,328/1,331 completed PM, 2,598/2,598 operating-time rows, and all 6 machine/panne part rows.
- The 6 unmatched PM history rows remain intact with `equipment_id IS NULL`; no approximate matching was used.
- `complete_engineering_pm` now carries the planned PM's `equipment_id` into the completed PM record.
- The supplier, return and lot module tables were verified empty before deletion. The `preferred_supplier_id`, `track_lots` and lot-link columns were also verified unused (zero non-null values) before removal.
- Removed tables: `suppliers`, `spare_part_supplier_quotes`, `stock_lots`, `stock_returns`, `stock_return_items`.
- Removed functions: `create_stock_return`, `register_stock_lot`, `validate_stock_lot_relations`, `private.can_access_stock_return`. The `private.can_access_notification` and `private.can_access_product` authorization functions were updated to remove references to the retired tables.
- Preserved `stock_serial_numbers` as a separate serial-tracking feature; only its unused `lot_id` link was removed.

The commercial/finance modules Achats, Ventes, Dépenses, Paiements and Clients were removed from the active UI and their seven dedicated tables/functions were dropped after confirming those module tables had zero rows. Existing stock movements, stock balances, equipment, products, spare parts, warehouses, requests, reservations and serial tracking were preserved.

Latest target advisor snapshot:
- Security: one informational RLS-enabled table without policies (`engineering_equipment_sync_nonces`), nine SECURITY DEFINER RPCs available to authenticated users (authorization must be reviewed function by function), and leaked-password protection disabled.
- Performance: 12 unindexed foreign keys, eight duplicate-index pairs and six multiple-permissive-policy findings. The 167 unused-index notices are not treated as deletion instructions; index removal requires workload review.
- The target is not certified as fully reconciled with both source databases. These counts describe the current target only, not source-to-target parity.

## Current blocker and release gates
The connected administration tools can inspect and modify SQL, but they do not provide a secure bulk database dump/restore, Auth identity export, or Storage binary transfer. A controlled source snapshot and reconciliation report are still required. Do not represent the current target as a completed full migration or production cutover.

