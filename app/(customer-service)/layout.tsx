import type { Metadata } from "next";

import { CustomerServiceShell } from "@/components/layouts/CustomerServiceShell";
import { SalesShell } from "@/components/layouts/SalesShell";
import { getSessionUser } from "@/lib/auth";

export const metadata: Metadata = {
  title: "Afrah Media — Customer Service",
};

export default async function CustomerServiceLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  const session = await getSessionUser();
  const role = session?.profile.role;
  if (role === "sales_executive") {
    return <SalesShell>{children}</SalesShell>;
  }
  return <CustomerServiceShell>{children}</CustomerServiceShell>;
}
