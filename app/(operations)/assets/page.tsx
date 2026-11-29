import { AssetsPage } from "@/components/operations/AssetsPage";
import { StaffAssetsPage } from "@/components/staff/StaffAssetsPage";
import { getSessionUser } from "@/lib/auth";

export default async function AssetsRoute() {
  const session = await getSessionUser();
  const role = session?.profile.role;
  if (role === "internal_staff") {
    return <StaffAssetsPage />;
  }
  return <AssetsPage />;
}
