import { CeoAnnouncementsPage } from "@/components/ceo/AnnouncementsPage";
import { StaffAnnouncementsPage } from "@/components/staff/StaffAnnouncementsPage";
import { getSessionUser } from "@/lib/auth";

export default async function CeoAnnouncementsRoute() {
  const session = await getSessionUser();
  const role = session?.profile.role;
  if (role === "internal_staff") {
    return <StaffAnnouncementsPage />;
  }
  return <CeoAnnouncementsPage />;
}
