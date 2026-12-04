# SOPHAL GMAO — source inventory and migration readiness

**Date:** 2026-12-04  
**Mode:** Read-only source inventory; target-only security hardening  
**Target project:** `hjuidamnavreywfguhww` (Europe / Ireland)

## Executive status

- The new SOPHAL GMAO project is reachable and active.
- Initial target audit found no business tables in `public`, no Auth users and no Storage buckets.
- The target security advisor initially reported `public.rls_auto_enable()` executable by `anon` and `authenticated`. Its execution privilege was revoked from `PUBLIC`, `anon` and `authenticated`. The event trigger remains installed for database-owned DDL events.
- Re-running the target security advisor returned no security findings at warning severity or above.
- No source database records, schemas, policies or users were changed. No data has yet been imported.

## Source inventory (estimated row counts)

Counts below are PostgreSQL planner statistics, not an exact export manifest. Exact counts must be collected during the controlled extraction.

### Gestion Stock Pro — project `kguywkmfiddztkpotmbo`

- 64 public business tables
- 26 Auth users
- 3 companies; 20 company members
- 446 organization equipment records
- 54 products; 9 product categories
- 41 spare-part detail records
- 76 equipment/part compatibility records
- 27 stock movements
- 11 spare-part requests and 11 request lines
- 4 warehouses; 2 storage locations; 3 suppliers
- 252 module permission rows; 67 scope assignment rows
- 92 platform audit log rows; 48 notifications
- Storage: 1 bucket and 1 object

### Engineering — project `ceetfduiikmnbahpmxbp`

- 12 public business tables
- 110 Auth users (planner estimate; exact count to be verified)
- 443 machines
- 999 breakdown records (`pannes`)
- 1,356 planned PM records
- 1,331 completed PM records
- 2,598 operating-time records
- 140 employee records and 241 employee/unit assignments
- 4 parts, 5 machine/part links and 1 breakdown/part usage link
- Also contains partial Stock Pro schemas under `stock_pro` and `stock_pro_private`; these overlap the dedicated Stock Pro source and must not be blindly imported as a second authoritative stock dataset.

## Canonical ownership and source mapping

| Domain | Authoritative source | Migration treatment |
|---|---|---|
| Companies, company members, sites, units, departments, services | Stock Pro | Preserve source IDs in mapping; validate company scope |
| Shared equipment registry | Stock Pro `org_equipment` plus Engineering `machines` | Reconcile by tag, serial, site/unit and reviewed identity mapping; never merge on display name alone |
| Spare parts catalogue and warehouse stock | Stock Pro | Preserve products, part details, lots, movements, warehouses and locations |
| Spare-part requests, reservations and issues | Stock Pro | Preserve request headers/lines and transaction history; link Engineering work-order references where validated |
| Breakdowns / corrective history | Engineering | Preserve every breakdown and original identifiers |
| PM plans and execution history | Engineering | Preserve schedule, tolerance, completion and technician references |
| Operating time / downtime | Engineering | Preserve time series and original source keys |
| Employees / source users | Both, with Engineering as employee HR source and Auth accounts handled separately | Match accounts only after identity review; do not copy password hashes |
| Permissions and scope assignments | Both, normalized into one reviewed authorization model | Map role and scope semantics; do not blindly union permissions |
| Audit logs / notifications / projects | Their owning source module | Preserve provenance and source IDs |

## Critical migration cautions

1. Engineering contains a partial Stock Pro data copy. Stock Pro is the canonical source for stock and warehouse transactions; Engineering's embedded `stock_pro` schema is an overlap to reconcile, not a second source to append blindly.
2. Engineering's `effectif` table includes `password_hash`. This field must never be migrated to the new identity store or exposed through ordinary employee APIs.
3. The sources have materially different Auth populations (26 vs approximately 110). Do not merge users based on username alone. Use verified email/employee identifiers and a controlled invitation/password-reset process. Password hashes and active sessions are not migrated.
4. Stock Pro has security-advisor findings involving anonymous access and SECURITY DEFINER RPCs; Engineering has critical SECURITY DEFINER views, privileged functions and legacy custom login RPCs. The source projects remain disconnected from the new app until their write paths and authorization are reviewed.
5. Estimated row counts are not a migration acceptance criterion. Exact per-table counts, foreign-key validation, financial/quantity totals, and storage-object manifests are required before and after transfer.

## Migration phases

1. Freeze neither source yet. Collect exact schema, constraints, policies, grants, function/view definitions, Auth identities and Storage object manifests.
2. Approve canonical DDL and least-privilege RLS model in the new non-production target.
3. Create source-to-target ID maps and deterministic equipment/part reconciliation rules.
4. Extract source records through supported client-side export, preserving original IDs and provenance. Never use server-side filesystem access.
5. Import in dependency order into the target in batches with idempotent migration keys and resumable checkpoints.
6. Reconcile exact counts, foreign keys, stock balances/movements, PM totals, downtime totals, users and attachments.
7. Run role, site/unit scope, cross-company negative tests and end-to-end Work Order → part request → reservation → issue → consumption tests.
8. Cut over only after acceptance and a separately approved window. Keep original projects intact and available for rollback until sign-off.

## Changes performed in this audit

- Target only: revoked direct `EXECUTE` privileges on `public.rls_auto_enable()` from `PUBLIC`, `anon` and `authenticated`.
- Verified target security advisor: no warning/critical security findings reported after the change.
- No source changes, no business schema migration, no record import, no user import, and no deployment.
