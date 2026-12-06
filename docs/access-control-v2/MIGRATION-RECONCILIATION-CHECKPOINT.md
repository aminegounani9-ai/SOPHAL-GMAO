# Migration reconciliation checkpoint — 2026-12-06

## Current status

<badge>Source recovery complete; provenance review open</badge>

Production project `hjuidamnavreywfguhww` contains **31 applied migration records**. The current `main` branch contains **21 SQL files** in `supabase/migrations`.

- **6** current files match applied production SQL byte-for-byte.
- **11** additional current files are content-equivalent to applied versions despite filename, whitespace, or comment drift.
- **25** production SQL payloads that did not have exact current-file matches have been recovered and archived with verified Git blob SHA-1 values.
- **14** applied production versions remain archive-only, with no current source file mapped.
- **3** repository-only files have effects already present in production but no corresponding migration ledger record.
- **1** repository-only commercial/finance removal file is untracked and incompatible with the current production catalog; do not replay it.

See [the complete production reconciliation report](../migration-reconciliation/PRODUCTION-RECONCILIATION.md) and the exact archive in `../migration-reconciliation/applied-sql/`.

## Safety boundary

- No SQL was applied during this audit.
- No `schema_migrations` row was inserted, updated, deleted, or repaired.
- No production schema, policies, grants, functions, Auth accounts, or operational data were changed.
- Do not run `supabase db push`, migration repair, or apply `supabase/access-control-v2.sql` while provenance gaps remain.

## Next required work

1. Resolve the provenance of the three catalog effects with no ledger record.
2. Confirm the history and intended disposition of the untracked commercial/finance removal SQL.
3. Review the fourteen archive-only migrations against the current schema and intended fresh-install sequence.
4. Complete the V2 schema/API review and server-side employee provisioning/password-change design.
5. Only then prepare a reviewed migration plan and obtain explicit approval before any production DDL.
