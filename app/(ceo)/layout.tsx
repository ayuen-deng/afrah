import type { Metadata } from "next";

import { CeoShell } from "@/components/layouts/CeoShell";
import { InternalStaffShell } from "@/components/layouts/InternalStaffShell";
import { SuperAdminShell } from "@/components/layouts/SuperAdminShell";
import { getSessionUser } from "@/lib/auth";

export const metadata: Metadata = {
  title: "Afrah Media — CEO",
};

export const dynamic = "force-dynamic";

export default async function CeoLayout({ children }: { children: React.ReactNode }) {
  const session = await getSessionUser();
  const role = session?.profile.role;
  if (role === "super_admin") {
    return <SuperAdminShell>{children}</SuperAdminShell>;
  }
  if (role === "internal_staff") {
    return <InternalStaffShell>{children}</InternalStaffShell>;
  }
  return <CeoShell>{children}</CeoShell>;
}
