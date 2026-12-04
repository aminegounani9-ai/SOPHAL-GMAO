# Read-only Audit Progress

**Snapshot date:** 2026-12-04  
**Scope:** source repositories and the two connected Supabase projects.  
**Mode:** inspection only. No database or application writes were performed.

## 1. Work completed

- Confirmed the new integration repository and documentation branch.
- Inspected live table, column, primary-key and foreign-key metadata in both Supabase projects.
- Reviewed RLS enablement, policy targets and predicates, role grants, SECURITY DEFINER function metadata and database views.
- Inspected the active Stock Pro Engineering SSO and equipment-sync Edge Function implementations.
- Added the [verified schema baseline](schema-baseline.md) using structural metadata only.

## 2. Engineering — security gate

The read-only review identified a **critical access-control remediation prerequisite** in the Engineering project. Integration must not proceed to production or expose a unified user experience until the existing access model has been redesigned, dependency-checked and tested.

Detailed policy names, function-level evidence and sensitive security observations are intentionally not reproduced in this public repository. They must be handled in a restricted security workpaper and shared only with authorized system owners.

No RLS policy, grant, function, table or user was changed during this audit.

## 3. Stock Pro — current observations

- The inspected public schema contains RLS policies targeted to authenticated users; no policy targeted to the anon role was found in the inspected schemas.
- The inspected policies for company membership, equipment, products, spare-part details, stock movements, requests and warehouses use company, module or organizational-scope checks. These predicates still require negative authorization tests with representative accounts.
- The `stock_balances` view is configured with `security_invoker=true`, so its reads are subject to the invoking user's permissions and underlying row security.
- The two stock-registration RPCs callable by anon use invoker rights and explicitly reject requests without an authenticated user. Keep these guards covered by tests.
- One archived relation in the private schema has RLS disabled. The current catalog check found no private-schema USAGE or direct table grants for anon/authenticated, so direct client access was not available in this inspection. Enabling RLS remains a defense-in-depth task after confirming no internal dependency.

These observations are a snapshot, not a blanket security certification.

## 4. SSO and equipment synchronization

The active Stock Pro Edge Functions use custom server-to-server authentication mechanisms in addition to the platform JWT setting:

- The SSO exchange validates a signed HS256 ticket and checks issuer, audience, company, subject, expiry, issue time and nonce before resolving the linked identity.
- The SSO nonce is consumed through a database function with a short expiry window and one-time storage.
- The equipment synchronization endpoint validates an HMAC signature, timestamp and nonce. A unique constraint exists on the company/nonce pair, providing replay protection for accepted requests.
- The equipment synchronization endpoint currently returns wildcard CORS headers. Restricting this to the required trusted origins is a hardening task; CORS is not a substitute for HMAC authentication.
- The Engineering-side ticket issuer and the complete browser-to-server trust chain still require end-to-end verification.

Do not interpret `verify_jwt=false` by itself as proof that these endpoints are unauthenticated; inspect and test their custom authentication path. Conversely, do not treat custom authentication as production-ready until issuer, secret storage, replay, authorization and failure behaviour have been tested.

## 5. Data-integrity observations

- Engineering uses text machine references in several operational tables, with relatively few declared foreign keys between its principal maintenance entities.
- Stock Pro has company-scoped UUID relationships and company-qualified constraints.
- The Stock Pro equipment table already contains source-system cross-reference fields for Engineering equipment.
- Equipment synchronization must use stable source identifiers and reconcile tag conflicts; it must not silently merge records by display label.
- Unit resolution should include both site and unit code, even though no duplicate unit codes across sites were found in the current Stock Pro snapshot.

## 6. Required next steps

1. Prepare a restricted Engineering security remediation workpaper.
2. Trace every legitimate Engineering login and data-access path before changing grants or RLS.
3. Design a least-privilege replacement model and test it in a non-production environment.
4. Verify the Engineering SSO ticket issuer against the Stock Pro verifier.
5. Tighten equipment-sync origin handling and test replay, duplicate tags, stale payloads and cross-site unit mapping.
6. Execute cross-company, cross-unit, anonymous, viewer-write and technician-approval denial tests.
7. Obtain explicit approval before any production remediation or migration.

## 7. Change boundary

This audit and documentation branch do not authorize production changes. Both Supabase projects and both original application repositories remain unchanged.
