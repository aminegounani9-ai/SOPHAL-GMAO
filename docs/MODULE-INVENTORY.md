# SOPHAL GMAO — Functional module inventory

This inventory records capabilities to preserve from the two source applications. It is a scope register, not a claim that the modules are already integrated in the unified shell.

## Maintenance Engineering (source: merouane-eng/Engineering)

- Dashboard and maintenance overview
- Equipment / machine register and equipment context
- Breakdown entry and breakdown register
- Work-order / intervention tracking and closure
- Spare-parts references associated with interventions (relationship to stock movements must be validated)
- Preventive maintenance planning
- Preventive maintenance execution and history
- Operating Time entry and operating-time history
- Technician/personnel references and role-aware workflows
- Maintenance KPIs: availability, MTBF, MTTR, downtime and breakdown trends where supported by source data
- Maintenance reports and traceability
- Authentication and role-aware access (admin, supervisor, technician and other source-defined roles)

## Gestion Stock Pro (source: aminegounani9-ai/gestion-stock-pro)

- Organisation / company management and settings
- Equipment references and Engineering equipment synchronization
- Spare-parts catalogue: SKU, barcode, category, unit, prices, minimum stock and activation state
- Categories and suppliers
- Warehouses and stock locations
- Stock dashboard, balances, thresholds and alerts
- Stock movements and opening stock
- Purchase orders and goods receipt
- Sales, customers, invoices and returns
- Transfers between warehouses
- Physical inventory and adjustments
- Customer returns and supplier returns
- Expenses and payment tracking
- Reports: purchases, sales, expenses, estimated gross margin, stock valuation, thresholds, receivables and payables
- Printable business documents
- Barcode / QR scanner and mobile warehouse assistant
- User invitations, roles, active/inactive state and access management
- Owner control centre and module controls
- Import / export centre
- Project management and Gantt/project tracking
- AI stock assistant (subject to provider configuration and security review)

## Unified platform capabilities

- Single branded entry point and navigation
- Separate Engineering and Stock Pro authentication/session boundaries until a reviewed SSO design exists
- Unified search only across explicitly authorized sources
- Shared notification centre with source attribution
- Cross-system equipment identity mapping
- Maintenance spare-part request, reservation, issue and return workflow
- Audit trail with actor, source system, timestamp and correlation ID
- Responsive desktop/tablet/mobile layouts
- French and English initially; Arabic/right-to-left support in the UX plan
- Feature flags to activate integrations only after their release gates pass

## Module status vocabulary

- `catalogued`: found in a source repository or confirmed project scope
- `imported`: source code and assets are present in this repository
- `integrated`: route, authentication, data adapter and permissions work end-to-end
- `verified`: automated and manual acceptance checks passed
- `released`: approved for production

A module must not be labelled integrated, verified or released based only on a navigation card or successful frontend build.
