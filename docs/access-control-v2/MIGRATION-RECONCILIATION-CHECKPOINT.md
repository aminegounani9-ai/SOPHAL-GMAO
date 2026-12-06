# Migration reconciliation checkpoint — 2026-12-06

## Scope

Read-only comparison between the 21 SQL files currently present in `main` and the 31 applied records in production `supabase_migrations.schema_migrations`.

The comparison calculates MD5 over each repository file's exact UTF-8 content and compares it with the stored migration SQL MD5 calculated as:

`md5(coalesce(array_to_string(statements, E'\\n'), ''))`

## Exact byte-for-byte matches found

| Repository file | Production version | Production name | MD5 |
|---|---|---|---|
| `20261205130000_enforce_company_scoped_warehouse_engineering_links.sql` | `20261205125514` | `enforce_company_scoped_warehouse_engineering_links` | `c0918d3a7fcd022315d7c59bee8992e5` |
| `20261205133000_enforce_company_scoped_organization_project_links.sql` | `20261205125550` | `enforce_company_scoped_organization_project_links` | `534eb0224af1f17742d069d93604e1cd` |
| `20261205140000_enforce_company_tenant_roots.sql` | `20261205125638` | `enforce_company_tenant_roots` | `4ecce1db2fe7e026a4a58999a8cf5a61` |
| `20261205143000_enforce_remaining_warehouse_catalog_links.sql` | `20261205125726` | `enforce_remaining_warehouse_catalog_links` | `564a0802a41cc7d5a4154c9bf8346490` |
| `20261205222607_enforce_company_membership_for_stock_and_project_team_rpc.sql` | `20261205222607` | `enforce_company_membership_for_stock_and_project_team_rpc` | `fb6feaee50872fa3722e97907d07bd1a` |
| `20261205232712_restrict_stock_movement_insert_to_operation_permissions.sql` | `20261205232712` | `restrict_stock_movement_insert_to_operation_permissions` | `6d4215e0f88b0b2ed09ac461e87628f0` |

## Files not proven to match an applied production record

The remaining 15 repository files did not produce an exact MD5 match against any of the 31 applied production records. This does **not** prove they are unapplied or semantically different: comments, formatting, edited content, or historical file renames may explain the difference. They must be compared against Git history and the stored SQL text before being moved, renamed, or removed.

## Safety decision

- No SQL migration was applied.
- No production table, row, policy, function, or migration-history record was modified.
- No current migration file was renamed, deleted, or overwritten.
- No `supabase db push`, migration repair, or schema migration history edit was performed.
- The 25 production records not yet linked to an exact repository-file hash remain unresolved; do not infer their absence from filename similarity alone.

## Next actions

1. Retrieve and preserve each production statement in bounded chunks where necessary.
2. Compare the 25 not-yet-matched production records with Git history, including files from earlier commits and branches.
3. Classify every repository-only file by exact content and intended deployment status.
4. Prepare a reviewed migration source reconciliation PR. Keep recovered historical SQL outside `supabase/migrations` until the deployment sequence and Supabase CLI history semantics are verified.
5. Do not deploy database changes until every applied and repository-only migration is accounted for.
