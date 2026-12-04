# API foundation contract

This document describes the deliberately limited API surface in the initial Cloudflare Worker foundation.

## Available routes

| Method | Route | Purpose | Data source |
|---|---|---|---|
| GET | `/api/health` | Process/liveness check | Worker runtime |
| GET | `/api/v1/system/status` | Reports which integrations are configured and enabled | Static deployment configuration |

## Current guarantees

- Both routes are read-only.
- No Supabase connection is made.
- Engineering and Stock Pro remain explicitly disabled.
- No credentials, database records, employee details or tenant data are returned.
- Unknown API routes return a JSON 404.
- Non-GET API requests return a JSON 405.
- API responses use `Cache-Control: no-store` and `X-Content-Type-Options: nosniff`.
- No permissive CORS policy is enabled.

## Before enabling an integration

1. Complete the source route and schema inventory for the relevant application.
2. Define a server-side binding/secret contract. Never put service-role keys in browser variables.
3. Implement user authentication and authorization before business data routes.
4. Preserve Stock Pro company/tenant scope on every query and mutation.
5. Remediate Engineering anonymous-access findings and run negative authorization tests.
6. Add idempotency, audit logging, retry handling and source-of-truth rules for cross-system synchronization.
7. Add automated tests for unauthenticated, cross-tenant, stale-write and duplicate-event cases.
8. Obtain explicit approval before any Production Supabase migration, policy/grant/function change or data write.

## Important limitation

The status endpoint is a deployment capability indicator, not proof that either source application has been integrated. Do not interpret `status: ok` from the health route as business-system readiness.
