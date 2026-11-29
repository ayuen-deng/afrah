import { createClient } from "@/lib/supabase/server";
import { type Role } from "@/lib/roles";

export async function getSessionUser() {
  const supabase = createClient();
  const {
    data: { user },
    error: authError,
  } = await supabase.auth.getUser();

  if (authError || !user) {
    return null;
  }

  const { data: profile } = await supabase
    .from("profiles")
    .select("id, role, full_name, phone, onboarding_completed_at")
    .eq("id", user.id)
    .single();

  return {
    user,
    profile: profile || {
      id: user.id,
      role: "customer" as Role,
      full_name: "",
      phone: "",
      onboarding_completed_at: null,
    },
  };
}

export async function requireRole(allowedRoles: Role[]) {
  const session = await getSessionUser();

  if (!session) {
    throw new Error("Authentication required.");
  }

  const userRole = session.profile.role as Role;
  if (!allowedRoles.includes(userRole)) {
    throw new Error("Forbidden: Insufficient privileges.");
  }

  return session;
}
