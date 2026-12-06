# Migration source classification

See [PRODUCTION-RECONCILIATION.md](./PRODUCTION-RECONCILIATION.md) for the full evidence and mapping.

## Result

- 31 production applied records: all SQL payloads preserved exactly.
- 6 current repository files: byte-for-byte matches.
- 11 current repository files: executable SQL content equivalent to an applied record, despite filename or formatting/comment differences.
- 3 current repository files: their effects are present in production, but no matching migration ledger entry exists.
- 1 current repository file: stale/incompatible with the production schema.
- 14 applied production records: archive-only, with no current repository source file mapped.

No production SQL was executed. The remaining work is provenance review, not migration replay.
