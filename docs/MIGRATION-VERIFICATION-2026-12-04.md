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
- Company-scoped RLS enabled. All 217 Stock Pro source policies were recreated with their module/role/scope rules; policies originally assigned to PUBLIC were narrowed to authenticated. Engineering received separate role-scoped policies. Current target: 260 policies across 76 RLS-enabled public tables, zero policies for anon.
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
- Foreign-key constraints: 0 unvalidated. Integrity triggers: 25, including stock-negative protection, hierarchy/scope validation, and audit logging. Notification/web-push triggers remain deferred until their secrets and recipient identities are configured.
- Security Advisor: one informational `rls_enabled_no_policy` finding remains on `engineering_equipment_sync_nonces`, intentionally closed until the Engineering SSO nonce flow is activated. Nine SECURITY DEFINER RPCs remain callable by authenticated users because the Stock Pro workflows require them; their bodies check membership, module permissions, and/or warehouse scope. Direct execution of the audit trigger function is revoked.
- Target Auth users: 0. Source Auth users and memberships were not cloned because password hashes cannot be migrated and identity mapping/invitations must be handled through Supabase Auth.
- User-dependent Stock Pro rows remain pending verified Auth identity mapping: 17 company memberships, 252 module-permission rows, 67 scope assignments, 12 warehouse-user access rows, 48 notifications, 32 audit-log rows, invitations, and push subscriptions. These rows contain source Auth UUIDs and were not copied into an empty Auth project.
- Source Storage bucket `company-branding` is public and contains one 24,732-byte PNG logo object. Target Storage currently has 0 objects. Binary transfer remains pending because no Storage binary-transfer action is available in the connected project tools.
- The application has a shared Engineering workspace and Stock Pro is configured to use the target Supabase URL and publishable key. GitHub typecheck and production build passed for code commit `683994bebc5d641ea233071ce589a7bae423f5a1`; Cloudflare build `ec228a12-7d73-4339-b519-7be37783098b` completed successfully; Worker deployment `c0bafdeb-c8d2-4dac-a32c-fd1dcc6bf364` is the latest deployment with 100% traffic for code commit `5dcde4cbc4bb1ab29e4bc1a806a7b1b957b478c4`.
- Do not call the platform production-ready until user invitations, Storage transfer, live RLS tests, cross-module request/issue tests, and end-to-end acceptance tests pass.
