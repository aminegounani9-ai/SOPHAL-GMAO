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
