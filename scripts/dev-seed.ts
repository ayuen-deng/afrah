import { createClient } from "@supabase/supabase-js";
import { type Role, roleLabels } from "../lib/roles";

const ALLOW_DEV_SEED = process.env.ALLOW_DEV_SEED;
const SUPABASE_URL = process.env.NEXT_PUBLIC_SUPABASE_URL;
const SERVICE_KEY = process.env.SUPABASE_SERVICE_ROLE_KEY;

if (!ALLOW_DEV_SEED || ALLOW_DEV_SEED !== "true") {
  console.error("Refusing to seed: ALLOW_DEV_SEED=true is required.");
  process.exit(1);
}

if (!SUPABASE_URL || !SERVICE_KEY) {
  console.error("Missing SUPABASE credentials in environment.");
  process.exit(1);
}

if (SUPABASE_URL.includes("prod") || process.env.NODE_ENV === "production") {
  console.error("Safety guard: Refusing to seed production database.");
  process.exit(1);
}

const supabaseAdmin = createClient(SUPABASE_URL, SERVICE_KEY, {
  auth: { autoRefreshToken: false, persistSession: false },
});

const DEFAULT_PASSWORD = process.env.DEV_SEED_PASSWORD || "Password123!";

const allRoles = Object.keys(roleLabels) as Role[];

async function seed() {
  console.log("Seeding test users for local/staging environment...");

  for (const role of allRoles) {
    const email = `dev_${role}@afrahmedia.ug`;
    const fullName = `Dev ${roleLabels[role]}`;
    const phone = "+256700000000";

    const { data: userList } = await supabaseAdmin.auth.admin.listUsers();
    let user = userList?.users?.find((u) => u.email === email);

    if (!user) {
      console.log(`Creating user: ${email} (${role})`);
      const { data: created, error } = await supabaseAdmin.auth.admin.createUser({
        email,
        password: DEFAULT_PASSWORD,
        email_confirm: true,
        user_metadata: { full_name: fullName, phone },
      });

      if (error || !created.user) {
        console.error(`Failed to create ${email}:`, error?.message);
        continue;
      }
      user = created.user;
    } else {
      console.log(`User ${email} already exists.`);
    }

    // Set role in profiles table via admin privileges
    const { error: profileError } = await supabaseAdmin
      .from("profiles")
      .upsert({
        id: user.id,
        role,
        full_name: fullName,
        phone,
        onboarding_completed_at: new Date().toISOString(),
      });

    if (profileError) {
      console.error(`Failed to update profile for ${email}:`, profileError.message);
    } else {
      console.log(`Assigned role '${role}' to ${email}`);
    }
  }

  console.log("Seeding complete.");
}

seed().catch((err) => {
  console.error("Seed failed:", err);
  process.exit(1);
});
