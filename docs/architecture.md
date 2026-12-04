# Target Architecture

## 1. Objective
Provide a unified SOPHAL GMAO experience for maintenance engineering and stock management while preserving the integrity and ownership boundaries of the existing systems.

## 2. Existing application boundaries

### Engineering
The assessed Engineering application is a React/Vite PWA with a Node/Express backend and legacy SQLite-oriented persistence in parts of the application. It also communicates with Supabase for selected workflows. Its domain includes equipment technical records, breakdowns, preventive maintenance, execution history, operating time, personnel references, spare-part links, SOPs and maintenance reporting.

**Deployment constraint:** a local SQLite file is not automatically durable or shared in a serverless/static hosting environment. The backend and persistence assumptions must be tested before selecting production hosting. Static-assets configuration alone does not host an Express API.

### Gestion Stock Pro
The assessed Stock Pro application is a React/TypeScript/Vite application integrated with Supabase Auth and Postgres. Its domain includes organisation structure, warehouses, stock, spare parts, requests, reservations, transfers, purchasing, inventory, returns, projects and related workflows.

## 3. Target logical architecture
- **Unified web client:** responsive desktop and mobile experience; French, English and Arabic; role-aware navigation.
- **Identity and access layer:** coherent sign-in experience, explicit identity linking and permission resolution.
- **Integration/API layer:** validates sessions, enforces authorization, routes domain requests, applies rate limits and records security events.
- **Engineering data domain:** remains owned by the Engineering data source during initial integration.
- **Stock data domain:** remains owned by the Stock Pro data source during initial integration.
- **Synchronization services:** explicit, observable and idempotent synchronization for approved cross-domain reference data.
- **Audit and monitoring:** traceable user actions, integration outcomes and operational errors.

A Cloudflare Worker/API Gateway is a candidate, not an unconditional decision. Validate runtime, database connectivity, secrets management, execution limits and Engineering persistence needs first.

## 4. Data boundary principle
The first release must not merge the two Supabase projects. Each domain continues to write to its existing source of truth. Cross-domain operations use documented APIs or controlled synchronization. The frontend must not bypass authorization by trusting client-supplied company, site, unit, warehouse or user identifiers.

## 5. Identity and SSO
1. Resolve users through trusted server-side identity mapping.
2. Link identities explicitly; never match accounts by display name alone.
3. Do not transfer password hashes between systems.
4. Validate token signature, issuer, audience, expiry and one-time nonce where applicable.
5. Prevent replay and reject revoked or inactive identities.
6. Derive company, site, unit, warehouse and module permissions server-side.
7. Keep service credentials on trusted server infrastructure only.

An existing SSO-related implementation was observed in Stock Pro. It must be reviewed and tested before reuse; its existence is not proof of production readiness.

## 6. Equipment and spare-part integration
Use stable cross-system identifiers rather than relying only on equipment tags, names or spare-part descriptions.

Recommended cross-reference attributes:
- source_system
- source_record_id
- canonical_record_id
- last_synced_at
- sync_status
- sync_error_code

Confirm exact identifier types and uniqueness constraints from both live schemas before implementation.

## 7. Deployment strategy
- Frontend: static/PWA hosting is suitable only for client assets.
- API/integration services: use a runtime compatible with the selected backend and required persistence.
- Engineering persistence: verify whether the deployed service needs a persistent volume or supported database migration.
- Secrets: configure through encrypted environment variables.
- Environments: isolate development, staging and production.
- Releases: use preview deployments, automated checks and documented rollback.

## 8. Non-goals for this foundation phase
- No database consolidation.
- No production data copy or migration.
- No deletion or renaming of existing tables.
- No production RLS, grants, function or trigger changes.
- No credential rotation or SSO activation.
- No production deployment or DNS change.

## 9. Acceptance criteria
- Every domain has a named source of truth.
- Every cross-domain flow has an API contract and authorization rule.
- Engineering persistence and hosting compatibility are proven.
- Identity linking and permission resolution are server-side.
- Synchronization is idempotent and observable.
- Integration failure never deletes or corrupts source records.
