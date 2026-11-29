export type Role =
  | "customer"
  | "customer_service_rep"
  | "sales_executive"
  | "head_of_design"
  | "designer"
  | "operations_manager"
  | "finance"
  | "ceo"
  | "technician"
  | "internal_staff"
  | "super_admin";

export const roleLabels: Record<Role, string> = {
  customer: "Customer",
  customer_service_rep: "Customer Service",
  sales_executive: "Sales",
  head_of_design: "Design Head",
  designer: "Designer",
  operations_manager: "Operations",
  finance: "Finance",
  ceo: "CEO",
  technician: "Technician",
  internal_staff: "Staff",
  super_admin: "Super Admin",
};

export const roleHome: Record<Role, string> = {
  customer: "/dashboard/customer",
  customer_service_rep: "/dashboard/customer-service",
  sales_executive: "/dashboard/sales",
  head_of_design: "/dashboard/design-head",
  designer: "/dashboard/designer",
  operations_manager: "/dashboard/operations",
  finance: "/dashboard/finance",
  ceo: "/dashboard/ceo",
  technician: "/dashboard/technician",
  internal_staff: "/dashboard/staff",
  super_admin: "/super-admin",
};

export const roleAllowedPrefixes: Record<Role, string[]> = {
  customer: ["/dashboard/customer", "/book"],
  customer_service_rep: [
    "/dashboard/customer-service",
    "/queries",
    "/visitors",
    "/quotes",
    "/book",
    "/customers",
    "/reminders",
  ],
  sales_executive: [
    "/dashboard/sales",
    "/pipeline",
    "/leads",
    "/clients",
    "/commission",
    "/quotes",
  ],
  head_of_design: [
    "/dashboard/design-head",
    "/queue",
    "/tasks",
    "/review",
    "/revisions",
    "/playlists",
    "/templates",
    "/team",
  ],
  designer: ["/dashboard/designer", "/tasks", "/performance", "/resources"],
  operations_manager: [
    "/dashboard/operations",
    "/people",
    "/office",
    "/screens",
    "/assets",
  ],
  finance: [
    "/dashboard/finance",
    "/invoices",
    "/payments",
    "/expenses",
    "/petty-cash",
    "/payroll",
    "/quickbooks",
    "/reports",
  ],
  ceo: [
    "/dashboard/ceo",
    "/map",
    "/approvals",
    "/kpis",
    "/analytics",
    "/announcements",
    "/settings",
    "/invoices",
  ],
  technician: ["/dashboard/technician", "/tasks", "/history", "/report"],
  internal_staff: [
    "/dashboard/staff",
    "/leave",
    "/assets",
    "/payslips",
    "/maintenance",
    "/announcements",
  ],
  super_admin: [
    "/super-admin",
    "/users",
    "/flags",
    "/audit",
    "/settings",
    "/integrations",
  ],
};

export const roleSwitcherOptions: Array<{ role: Role; label: string; home: string }> = (
  Object.entries(roleLabels) as Array<[Role, string]>
).map(([role, label]) => ({
  role,
  label,
  home: roleHome[role],
}));

export function inferRoleFromLabel(label: string): Role | null {
  const normalized = label.trim().toLowerCase();
  const entry = Object.entries(roleLabels).find(([, value]) => value.toLowerCase() === normalized);
  return entry ? (entry[0] as Role) : null;
}
