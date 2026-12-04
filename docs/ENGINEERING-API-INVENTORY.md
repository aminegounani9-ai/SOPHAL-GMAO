# Engineering API inventory for the SOPHAL GMAO migration

## Scope and source

This inventory was extracted from the preserved legacy source:
`integrations/engineering/legacy-server/server.js.reference`.

It is a migration checklist, not an approval to expose or run the legacy server. The current Engineering UI remains inactive in SOPHAL GMAO.

## Runtime characteristics to replace

- Runtime: Express API with SQL.js local database persistence.
- Startup: database initialization and schema creation/alteration are invoked by the legacy server startup path.
- Remote data access: direct Supabase REST calls using the configured anon key.
- Authentication: custom signed session token and bcrypt password verification against the legacy `effectif` records.
- The local SQL.js database is not an acceptable durable multi-instance production store.
- The existing route-level authentication and role checks must be translated into explicit server-side authorization policies and verified against the real Supabase schema before activation.

## Endpoint inventory

| Method | Route | Legacy gate / purpose |
|---|---|---|
| GET | `/api/health` | Public health response |
| GET | `/api/supabase/status` | Public configuration/connectivity status |
| GET | `/api/auth/usernames` | Public username discovery for login |
| POST | `/api/auth/login` | Public login |
| POST | `/api/auth/logout` | Authenticated |
| GET | `/api/me` | Authenticated current user |
| GET | `/api/saisie/context` | Authenticated breakdown-entry context |
| GET | `/api/pm/context` | Authenticated PM context |
| GET | `/api/operating/context` | Authenticated operating-time context |
| POST | `/api/operating` | Authenticated operating-time write |
| GET | `/api/pieces/context` | Authenticated spare-parts context |
| POST | `/api/pieces` | Authenticated spare-part write |
| POST | `/api/pieces/:id/machines` | Authenticated piece/equipment association |
| GET | `/api/dashboard` | Authenticated; accueil module role |
| GET | `/api/modules/:module` | Authenticated; role checked per module |
| POST | `/api/pm` | Authenticated; admin/supervisor and unit checks |
| POST | `/api/pm/:id/realiser` | Authenticated; unit check |
| PUT | `/api/users/:id/password` | Authenticated; settings-module role |
| PUT | `/api/users/:id/role` | Authenticated; settings-module role |
| GET | `/api/effectif/context` | Authenticated; effectif-module role |
| POST | `/api/effectif` | Authenticated; effectif-module role |
| PUT | `/api/effectif/:id` | Authenticated; effectif-module role |
| POST | `/api/pannes` | Authenticated breakdown creation |
| PUT | `/api/tables/pannes/:id` | Authenticated breakdown update |
| GET | `/api/tables/:table` | Authenticated generic table read |
| POST | `/api/tables/:table` | Authenticated generic table create (legacy implementation is restricted) |
| PUT | `/api/tables/:table/:id` | Authenticated generic table update (legacy implementation is restricted) |
| DELETE | `/api/tables/:table/:id` | Authenticated generic table delete (legacy implementation is restricted) |

The SPA fallback `GET *` is a static frontend route, not an API data endpoint.

## Migration order

1. **Identity and authorization contract**
   - Define the authoritative user identity, role, active status, and unit assignments.
   - Enforce authentication, role checks, and unit/company scope on the server for every operation.
   - Do not copy password hashes or trust client-provided role/unit fields.
2. **Read-only APIs**
   - Health and non-sensitive status.
   - Equipment, employee, breakdown, PM, operating-time, spare-parts, SOP and dashboard reads.
   - Add pagination, bounded filters, and explicit field projections.
3. **Controlled write APIs**
   - Breakdown creation/update.
   - PM planning and realization.
   - Operating-time entry.
   - Spare-part master/association operations.
   - Employee administration and SOP operations only after approval-specific role checks.
4. **Cross-system workflows**
   - Replace direct writes to stock balances with the authenticated stock request/reservation/issue workflow.
   - Use stable equipment UUID plus company/site/unit mapping; equipment tag alone is not a cross-system identity.
5. **Retire legacy persistence**
   - No SQL.js cache or startup schema mutation in the production runtime.
   - Add backups, audit events, idempotency, concurrency controls and reconciliation.

## Required verification before activation

- Route-by-route API contract tests for request shape, response shape and error behavior.
- Negative authorization tests for anonymous users, wrong roles, wrong units and cross-company records.
- Tests for concurrent updates, duplicate PM creation, PM realization atomicity and stock request idempotency.
- Confirm live table columns, constraints, RLS policies, grants, views and RPC behavior from a read-only schema audit.
- No Production migrations, RLS/grant/RPC changes, imports or writes without separate explicit approval.

## Current status

Inventory completed from source code. No API route was deployed, no database was changed, and no Production record was read or written as part of this inventory.
