import type { Metadata } from "next";

import { OperationsShell } from "@/components/layouts/OperationsShell";
import { InternalStaffShell } from "@/components/layouts/InternalStaffShell";
import { getSessionUser } from "@/lib/auth";

export const metadata: Metadata = {
  title: "Afrah Media — Operations",
};

export const dynamic = "force-dynamic";

export default async function OperationsLayout({ children }: { children: React.ReactNode }) {
  const session = await getSessionUser();
  const role = session?.profile.role;
  if (role === "internal_staff") {
    return <InternalStaffShell>{children}</InternalStaffShell>;
  }
  return <OperationsShell>{children}</OperationsShell>;
}
