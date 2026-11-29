import { CeoSettingsPage } from "@/components/ceo/SettingsPage";
import { SuperAdminSettingsPage } from "@/components/super-admin/SuperAdminSettingsPage";
import { getSessionUser } from "@/lib/auth";

export default async function CeoSettingsRoute() {
  const session = await getSessionUser();
  const role = session?.profile.role;
  if (role === "super_admin") {
    return <SuperAdminSettingsPage />;
  }
  return <CeoSettingsPage />;
}
