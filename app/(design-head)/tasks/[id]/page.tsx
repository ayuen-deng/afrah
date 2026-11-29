import { redirect } from "next/navigation";

import { DesignerTaskDetailPage } from "@/components/designer/DesignerTaskDetailPage";
import { TechnicianTaskDetailPage } from "@/components/technician/TechnicianTaskDetailPage";
import { getSessionUser } from "@/lib/auth";

export default async function SharedTaskDetailPage({
  params,
}: {
  params: { id: string };
}) {
  const session = await getSessionUser();
  const role = session?.profile.role;
  if (role === "designer") {
    return <DesignerTaskDetailPage taskId={params.id} />;
  }
  if (role === "technician") {
    return <TechnicianTaskDetailPage taskId={params.id} />;
  }
  redirect("/tasks");
}
