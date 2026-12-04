# Stock Pro source integration

This directory contains the original Gestion Stock Pro React/TypeScript frontend source imported from `aminegounani9-ai/gestion-stock-pro`.

- Source snapshot: `main` at import time.
- Original modules and their CSS are retained under `src/`.
- Public assets are retained under `public/stock-pro/`.
- Original dependency manifest is preserved as `source-package.json`.

## Activation status

The source is preserved, but it is not yet mounted as the active SOPHAL GMAO route. Before activation:
1. Merge and lock compatible dependencies in the root package.
2. Configure the Stock Pro Supabase URL and publishable key using environment variables only.
3. Validate login, company isolation, role scopes and negative authorization tests.
4. Verify the mobile scanner on HTTPS and real devices.
5. Confirm all required database schema/functions already exist; do not apply source migrations automatically.

No Supabase migrations or production data changes are executed by importing these files.
