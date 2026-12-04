# Engineering source integration

This directory preserves the original Engineering React frontend from `merouane-eng/Engineering`.

- React frontend, styles, i18n and service-worker registration are retained under `integrations/engineering/`.
- Original public assets are retained under `public/engineering/`.
- The frontend calls the original `/api/*` contract.

## Activation status

The frontend is preserved but not mounted as a live module. Its original Express + SQL.js backend is not a Cloudflare Worker-compatible runtime and requires a durable-storage redesign and security remediation before any production connection. Do not expose the legacy backend directly or connect it to Production from this UI.

No source database, Supabase project, employee account or production record is changed by this import.
