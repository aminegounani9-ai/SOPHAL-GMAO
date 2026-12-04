# SOPHAL GMAO Verification Snapshot — 2026-12-04

## Target Supabase project
- Project ref: `hjuidamnavreywfguhww`
- Status: `ACTIVE_HEALTHY`
- PostgreSQL: 17
- Region: `eu-west-1` (Europe/Ireland)
- Public application tables: **0**
- Auth users in target at inspection: **0**
- Storage buckets/objects in target at inspection: **0**
- Security checks: complete, no findings returned.
- Performance checks: complete, no findings returned.
- Health checks: complete, no findings returned.
- Target is intentionally not connected to the production browser client.

## Source Engineering
- Project ref: `ceetfduiikmnbahpmxbp`
- Source remains unchanged.
- Latest warning/critical scan includes:
  - 2 SECURITY DEFINER views in the public schema.
  - 6 SECURITY DEFINER functions executable by anon, including account-creation and login-related functions.
  - Additional mutable search_path function findings and RLS policy coverage issues were observed in the prior audit.
- Treat as source findings only; do not replay unsafe grants/functions/views into target.

## Source Gestion Stock Pro
- Project ref: `kguywkmfiddztkpotmbo`
- Source remains unchanged.
- Latest warning scan reports 63 anonymous-access policy findings across public tables. Each policy must be reviewed in context; do not bulk-revoke without understanding intended access and client flows.

## Repository and CI
- Repo: `aminegounani9-ai/SOPHAL-GMAO`
- Branch: `main`
- Latest runbook commit at snapshot: `73cc624db8d7a8af3923e5870b9c8671b9bf7541`
- GitHub Actions run #16 for that commit: **success**.
- README updated afterward to describe target readiness accurately; its next push workflow must be checked independently.

## Migration status
- Schema baseline and controlled migration runbook committed.
- No operational business rows, Auth identities, or Storage binaries transferred.
- No unified application schema or production sync workflow deployed.
- No production cutover performed.

## Why migration is still blocked
The connected database administration interface supports catalog inspection and SQL execution, but does not expose a secure bulk dump/restore or Storage binary transfer workflow. A consistent source export/import path is required to preserve data and validate referential integrity. Do not fabricate data or declare migration complete based on schema inspection.

## Required completion evidence
1. Consistent source snapshots and object manifests.
2. Exact per-table source/target row counts.
3. FK and sequence validation.
4. Stock movement and derived balance reconciliation by company/product/warehouse.
5. PM, breakdown, operating-time and downtime reconciliation.
6. Verified user identity mapping and least-privilege scope tests.
7. Storage object count and checksum parity.
8. End-to-end Work Order → spare request → reservation → issue → consumption trace.
9. Backup/restore rehearsal and explicit owner cutover approval.
