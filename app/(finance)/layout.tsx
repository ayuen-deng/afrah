import type { Metadata } from "next";

import { CeoShell } from "@/components/layouts/CeoShell";
import { FinanceShell } from "@/components/layouts/FinanceShell";
import { getSessionUser } from "@/lib/auth";

export const metadata: Metadata = {
  title: "Afrah Media — Finance",
};

export const dynamic = "force-dynamic";

export default async function FinanceLayout({ children }: { children: React.ReactNode }) {
  const session = await getSessionUser();
  const role = session?.profile.role;
  if (role === "ceo") {
    return <CeoShell>{children}</CeoShell>;
  }
  return <FinanceShell>{children}</FinanceShell>;
}
