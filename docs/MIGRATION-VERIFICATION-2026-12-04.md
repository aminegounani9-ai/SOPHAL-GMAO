# SOPHAL GMAO — migration verification snapshot

Date: 2026-12-04  
Target: `hjuidamnavreywfguhww` (SOPHAL-GMAO, eu-west-1)  
Sources: Engineering `ceetfduiikmnbahpmxbp`; Stock Pro `kguywkmfiddztkpotmbo`

## Safety boundary

- Both source Supabase projects and source repositories remain unchanged.
- All imported operational rows were copied to the new target project.
- No password hashes, Auth credentials, sessions, or API secrets were copied.
- Engineering `panne_pieces` remains a legacy maintenance reference. It was not converted into stock ledger movements.
- No production cutover has been performed.

## Stock Pro schema and data

- 64 source public tables recreated in the target, with their constraints and indexes.
- Company-scoped RLS enabled. The target contains 298 RLS policies across 76 RLS-enabled public tables after the Engineering/Stock link additions.
- Core imported row counts:
  - Company: 1
  - Organization: 8 managements, 11 sites, 14 services, 17 units, 4 departments
  - Equipment: 446
  - Products: 42; categories: 5; spare-part details: 41
  - Equipment/part compatibility: 76
  - Warehouses: 2; storage locations: 2
  - Spare-part requests: 11; request items: 11
  - Stock movements: 15
  - Spare-part unit assignments: 43
  - Warehouse service assignments: 4; warehouse unit assignments: 8
  - Projects: 3; project tasks: 5
- Source/target checksums match for products, equipment, and stock movements.
- The derived stock balance view matches source at all 6 product/warehouse rows; total on-hand quantity is 181.

## Engineering schema and data

- Added the Engineering tables in the target with company-scoped RLS.
- `public.machines` is now a compatibility view over canonical `org_equipment`.
- 443 of 443 Engineering machines were linked by exact `machines.uuid = org_equipment.source_equipment_uuid`; 443 unique mappings, zero unmapped.
- Imported and hash-verified:
  - Employees: 140 (without `password_hash`)
  - Employee/unit assignments: 241
  - Breakdowns: 999
  - Planned PM: 1,356
  - Completed PM: 1,331
  - Operating-time rows: 2,598
  - Legacy part references: 4
  - Machine/part links: 5
  - Breakdown/part history links: 1
- SOP metadata rows in the source were 0.
- Added atomic RPC `complete_engineering_pm` for PM completion and table `engineering_stock_work_order_links` to link a maintenance WO to an existing Stock Pro request.

## Verification and outstanding blockers

- Stock ledger checksums and all six derived balance rows match the source.
- Engineering row counts and UUID/ID hashes match the source for all imported Engineering operational tables.
- Foreign-key constraints: 0 unvalidated.
- Security Advisor: two informational `rls_enabled_no_policy` findings remain on `platform_deployments` and `platform_security_events`; both tables are intentionally closed with no policies.
- Target Auth users: 0. Source Auth users and memberships were not cloned because password hashes cannot be migrated and identity mapping/invitations must be handled through Supabase Auth.
- User-dependent Stock Pro rows (memberships, role/scope assignments, notifications, invitations, and push subscriptions) remain pending verified Auth identity mapping.
- Source Storage has 1 object; target Storage currently has 0. Binary Storage transfer and object-manifest verification remain pending.
- The application has a shared Engineering workspace and Stock Pro is configured to use the target Supabase URL and publishable key. GitHub typecheck and production build passed for code commit `683994bebc5d641ea233071ce589a7bae423f5a1`; Cloudflare build `ec228a12-7d73-4339-b519-7be37783098b` completed successfully; Worker deployment `15a6c199-e8a6-488e-81ed-719428f7ebd4` is the latest deployment with 100% traffic.
- Do not call the platform production-ready until user invitations, Storage transfer, live RLS tests, cross-module request/issue tests, and end-to-end acceptance tests pass.
