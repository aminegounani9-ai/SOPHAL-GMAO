# Stock Pro source integration

This directory contains the original Gestion Stock Pro React/TypeScript frontend imported from `aminegounani9-ai/gestion-stock-pro`.

## Imported and mounted modules

- Main Stock Pro application and navigation
- Spare parts catalogue and dashboard
- Equipment management and equipment-to-parts workflows
- Mobile Warehouse Assistant and QR/barcode scanner
- Stock operations, warehouses and warehouse map
- Organization and assignments
- User management and control centres
- Purchases, sales, inventory, transfers, returns, reports and projects
- Import/export tools and supporting libraries

Original CSS, component files and public assets are preserved. The application is mounted in SOPHAL GMAO under **Gestion de stock**.

The Excel import/export module uses the official SheetJS 0.20.3 distribution (the npm registry's 0.18.5 release has known high-severity advisories). Spreadsheet imports are bounded to 10 MiB and 5,000 data rows per file; formula and HTML cell parsing are disabled for imports.

## Configuration

The Supabase client requires explicit environment variables:

```env
VITE_SUPABASE_URL=
VITE_SUPABASE_PUBLISHABLE_KEY=
```

Use the publishable key only. Never place `service_role` or `sb_secret` keys in browser variables.

Without configuration, the Stock Pro data connection remains unavailable. Configure a non-production environment first and validate authentication, company isolation, role permissions, stock transaction rules and mobile scanning over HTTPS.

## Database scripts

The original Supabase migrations and Edge Functions are kept under `source-reference/` for traceability. They are **reference files only** and are not executed or deployed automatically. Compare them with the live schema and deployed functions before any separately approved change.
