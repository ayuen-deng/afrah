# Architecture: Afrah Media ERP

## 1. System Overview
Afrah Media ERP is a digital out-of-home (DOOH) network management system for Uganda.
- **Hosting / Compute**: Vercel (Next.js 14.2 App Router, Node.js runtime).
- **Backend / Database**: Supabase (PostgreSQL 15+, Auth, Storage, Edge Functions, pg_cron).
- **Architecture**: Modular Monolith. Presentation is handled by Next.js role route groups (`app/(role)/*`), while domain logic is encapsulated inside dedicated modules (`modules/<domain>/*`).

---

## 2. Core Architectural Principles
1. **Monolith First**: One codebase, one database per environment (local dev, staging, production). No microservices, Kubernetes, or extraneous brokers.
2. **Domain Encapsulation**:
   - Every business domain lives under `modules/<domain>/`.
   - `index.ts` is the **only public interface** of a module.
   - Internal services, table queries, and domain models are private to the module.
   - Direct cross-module imports or database queries bypassing the public module API are prohibited.
3. **Thin Presentation**:
   - Pages, server actions, and API routes validate input (Zod), verify authorization (`requireRole`), invoke domain module methods, and return.
   - No direct SQL or raw table mutations in UI components or route handlers.
4. **PostgreSQL as the Security & Integrity Boundary**:
   - Row-Level Security (RLS) is active on every table.
   - All role-based updates run via security-definer RPC functions with a fixed `search_path = public`.
   - Money is stored strictly as integer UGX (`bigint`), never floating-point or numeric currency decimals.
   - Double-booking prevention is enforced with PostgreSQL exclusion constraints (`EXCLUDE USING gist`).
   - Audit trail is guaranteed via append-only triggers recording into `audit_log`.
5. **Session & Role Enforcement**:
   - Authentication is handled exclusively through Supabase Auth (JWT).
   - Middleware refreshes session cookies and provides UX redirects.
   - Server-side functions execute authoritative authorization via `requireRole()`.
6. **Background Work & Jobs**:
   - Handled via Postgres-native tooling (`pg_cron`) or Supabase Edge Functions. No BullMQ or Redis.

---

## 3. Roles Hierarchy
Exactly 11 roles are defined (`app_role` enum):
1. `customer`
2. `customer_service_rep`
3. `sales_executive`
4. `head_of_design`
5. `designer`
6. `operations_manager`
7. `finance`
8. `ceo`
9. `technician`
10. `internal_staff`
11. `super_admin`

---

## 4. Planned Module Map
- `modules/inventory`: Screens, hardware status, resolutions, locations.
- `modules/pricing`: Deterministic rate calculation, peak multipliers, VAT (18%).
- `modules/bookings`: Availability checking, reservation holds, scheduling exclusions.
- `modules/customers`: CRM records, visitor logs, interaction history.
- `modules/creatives`: Asset ingestion, screen spec validation, design workflow.
- `modules/finance`: Invoicing, payments (Pesapal v3 / Mobile Money), petty cash, payroll ledger.
- `modules/sales`: Lead tracking, pipeline stages, commission calculation.
- `modules/operations`: HR, employee records, asset tracking, maintenance dispatches.
- `modules/notifications`: In-app notification queue, outbox processing (SMS/Email).
- `modules/admin`: Global tenant settings, feature flags, role management, audit query logs.
