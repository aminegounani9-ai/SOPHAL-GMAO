# Functional Module Inventory

The integration scope is **ALL modules** from both source applications. This inventory is a scope register, not a claim that every module has already been technically validated or integrated.

## 1. Engineering modules
- Equipment / machine register
- Breakdown and failure management
- Preventive maintenance planning
- PM execution and history
- Operating time tracking
- Personnel & skills module, employees and technician references
- Personnel assignments and permissions scoped by management, site, service, unit, equipment and warehouse
- Spare-parts references and machine/part relationships
- SOPs and maintenance procedures
- Maintenance reports and KPIs

## 2. Stock Pro — organisation and access
- Companies, sites, units, services, departments and management structures
- Equipment organisation records
- Company members and user invitations
- User module permissions and scope assignments, including management-level scopes

## 3. Stock Pro — warehouse and catalogue
- Warehouses and storage locations
- Warehouse user access
- Warehouse/unit assignments and warehouse/service assignments
- Products and product categories
- Spare-part details
- Spare-part/equipment compatibility
- Spare-part/unit assignments

## 4. Stock Pro — stock operations
- Stock balances
- Stock movements
- Lots and serial numbers
- Spare-part requests and request items
- Reservations
- Stock transfers and transfer items
- Inventory counts and count items
- Stock returns and return items
- Spare-part repair cycles

## 5. Stock Pro — procurement and suppliers
- Suppliers
- Purchase orders and purchase-order items
- Supplier quotations / spare-part supplier quotes

## 6. Stock Pro — projects and business workflows
- Projects, tasks and milestones
- Project risks and issues
- Project documents and meetings
- Change requests and RACI assignments
- Expenses and customers
- Sales and sale items
- Payment transactions

## 7. Stock Pro — platform services
- Notifications and push subscriptions
- Platform audit logs
- Platform security events
- Platform application errors
- Platform deployments
- Project activity

## 8. Integration requirements for every module
Record current routes and workflows; source tables, views, RPCs, Edge Functions and storage buckets; roles and permission checks; company/site/unit/warehouse scope; CRUD/export operations; dependencies; validation and status transitions; reports, notifications and background jobs; mobile/PWA behaviour and scanning requirements; acceptance tests and migration risks.

## 9. Preservation rule
No module is to be removed, hidden or replaced merely because it is not part of the first release. Any proposed deprecation requires a documented impact assessment and explicit approval.
