import type { Metadata } from "next";

import { DesignerShell } from "@/components/layouts/DesignerShell";
import { DesignHeadShell } from "@/components/layouts/DesignHeadShell";
import { TechnicianShell } from "@/components/layouts/TechnicianShell";
import { getSessionUser } from "@/lib/auth";

export const metadata: Metadata = {
  title: "Afrah Media — Design Head",
};

export default async function DesignHeadLayout({ children }: { children: React.ReactNode }) {
  const session = await getSessionUser();
  const role = session?.profile.role;
  if (role === "designer") {
    return <DesignerShell>{children}</DesignerShell>;
  }
  if (role === "technician") {
    return <TechnicianShell>{children}</TechnicianShell>;
  }
  return <DesignHeadShell>{children}</DesignHeadShell>;
}
