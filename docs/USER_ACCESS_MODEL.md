# SOPHAL GMAO — User roles and assignment model

## Role catalog

The existing role catalog contains the following system roles:

- Administration: Owner, Admin
- Management: Director, Manager, Supervisor, Shift Leader
- Engineering: Technician, Civil Work Technician, Maintenance Planner, Reliability Engineer
- Warehouse and procurement: Warehouse Manager (Responsable Magasin), Storekeeper (Magasinier), Stock Controller, Procurement Officer
- Other functions: Helper, Production Supervisor, Quality Officer, Project Responsible, Document Controller, Viewer/Auditor

The primary role remains stored on `company_members.role`. Additional roles are stored in `user_role_assignments`; the application resolves the highest-ranked assigned role for the user's management capabilities. Owner is protected and cannot be assigned through ordinary team-user provisioning.

## Assignment model

A user can have multiple independent data scopes in `user_scope_assignments`:

- Site
- Service
- Unit
- Department
- Equipment
- Warehouse

The same account can therefore be assigned to multiple Engineering units and multiple stock warehouses. Each assignment has its own action rights. A manager may delegate only scopes and actions that are within their own authorized scope; Owner/Admin can manage company assignments.

## Module access

Effective access is the intersection of:
1. User's module permissions (`user_module_permissions`)
2. Scope assignments and per-scope action rights (`user_scope_assignments`)
3. Database Row Level Security (RLS)
4. Server-side authorization in Supabase Edge Functions

Navigation visibility is not a security boundary. RLS remains the enforcement layer for reading and writing records.

## New account workflow

1. Create the account and select one or more roles.
2. Select one or more permitted scopes across Engineering and Stock.
3. Configure the module permission matrix.
4. Verify that at least one module has `can_view = true` and at least one data scope has `can_view = true` for non-admin users.
5. Approve the account. The account remains inactive until this approval succeeds.

## Operational safeguards

- Do not assign Owner through ordinary account creation or editing.
- Do not grant Admin as an additional role; Admin must be the primary role.
- Do not grant a manager a scope or action that the manager does not possess.
- Preserve existing users, assignments, permission rows and audit history when changing the model.
- Verify each module independently with an account that has only the relevant scope.

## Central Personnel identity and Engineering assignment integration

The user administration workspace is the single control surface for account identity, roles, module permissions and data scopes across Engineering and Stock. The standalone Engineering Personnel navigation entry is removed; the Personnel register is embedded under the central Users workspace and is shown only to Owner/Admin.

### Identity bridge

- effectif_user_links links an existing Personnel record (effectif.id) to one existing Supabase Auth identity (auth.users.id).
- Links are created only by an unambiguous exact email match or an explicit administrator selection. No name-only matching is allowed.
- Existing accounts are not created, activated, approved, or assigned new roles by linking.
- Current exact-match import: 106 Personnel records linked to 106 existing company member accounts. Of those, 1 membership is active and 105 are inactive; this integration did not reactivate any account.
- Personnel records without a verified account link remain unlinked until an administrator explicitly selects an existing account.

### One assignment source for linked personnel

- user_scope_assignments is the canonical access scope for linked users across all modules, including Engineering and Stock.
- Existing effectif_unites rows remain preserved as the legacy Personnel register source.
- engineering_legacy_scope_mappings maps verified legacy labels to canonical Site/Service/Unit identifiers.
- 160 existing Personnel unit/service assignments were added to the central scope model for 66 linked users. New rows start with view-only scope rights; module permissions and further action rights remain separately controlled by the central permission matrix.
- 9 legacy assignment labels remain unmapped because no unique canonical scope could be verified. They are retained in the legacy Personnel data and are not converted into access scopes by guesswork.
- sync_effectif_user_scopes is an admin-guarded synchronization function. It preserves non-Engineering scopes and does not overwrite rights on existing matching assignments.

### Competence data boundary

Dedicated tables are now available: employee_competency_catalog, effectif_competency_assessments, and effectif_development_records. The central Personnel workspace includes competency catalog management, employee proficiency assessments (levels 1–5), and training/authorization/certification records with issue and expiry dates. Selecting a Personnel dossier now selects its linked login account and loads that account’s role, scope, and module-permission context; selecting a linked account also opens its Personnel dossier. The legacy Engineering `Effectif` destination is no longer exposed as a standalone navigation item; the existing personnel editor is embedded only inside the central User Management page. The `engPeople` module key is removed from the active module registry. Existing legacy permission rows are retained for audit/history and are not used to expose a separate module. These tables start empty: no competency, training, or authorization records were fabricated or inferred. Their RLS policies restrict access to Owner/Admin until a validated delegation model is introduced.
### Account activation visibility

- The central Personnel directory distinguishes an unlinked record, a linked active account, a linked inactive account, and an unavailable account status.
- The directory summary counts linked active and inactive accounts separately so administrators can review access readiness without opening each record.
- Linking a Personnel record never changes the linked account's active/approval state. Account activation remains an explicit approval workflow after permissions and scope coverage are reviewed.
- Do not bulk-activate the 105 inactive linked accounts based only on Personnel active status. Validate identity, employment status, role, scope, and module permissions before approving each account.
