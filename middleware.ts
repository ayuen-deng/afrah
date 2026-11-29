import { type NextRequest, NextResponse } from "next/server";
import { createServerClient } from "@supabase/ssr";
import { roleAllowedPrefixes, roleHome, type Role } from "@/lib/roles";

const publicPrefixes = ["/", "/login", "/signup", "/reset-password"];

function isPublicPath(pathname: string) {
  if (pathname === "/") return true;
  return publicPrefixes.some(
    (p) => p !== "/" && (pathname === p || pathname.startsWith(`${p}/`))
  );
}

function isAllowedForRole(role: Role, pathname: string) {
  const prefixes = roleAllowedPrefixes[role];
  if (!prefixes) return false;
  return prefixes.some((p) => pathname === p || pathname.startsWith(`${p}/`));
}

// Explicit API allowlist: unauthenticated calls permitted only to public auth endpoints & webhooks
const publicApiRoutes = [
  "/api/auth/login",
  "/api/auth/signup",
  "/api/auth/reset-password",
  "/api/payments/pesapal/ipn",
];

export async function middleware(request: NextRequest) {
  const { pathname } = request.nextUrl;

  let response = NextResponse.next({
    request: {
      headers: request.headers,
    },
  });

  const supabaseUrl = process.env.NEXT_PUBLIC_SUPABASE_URL || "";
  const supabaseKey = process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY || "";

  // If env not provided in early dev/CI, bypass auth redirect
  if (!supabaseUrl || !supabaseKey) {
    return response;
  }

  const supabase = createServerClient(supabaseUrl, supabaseKey, {
    cookies: {
      getAll() {
        return request.cookies.getAll();
      },
      setAll(cookiesToSet) {
        cookiesToSet.forEach(({ name, value }) =>
          request.cookies.set(name, value)
        );
        response = NextResponse.next({
          request: {
            headers: request.headers,
          },
        });
        cookiesToSet.forEach(({ name, value, options }) =>
          response.cookies.set(name, value, options)
        );
      },
    },
  });

  const {
    data: { user },
  } = await supabase.auth.getUser();

  // 1. API Route Protection (Explicit Allowlist)
  if (pathname.startsWith("/api/")) {
    if (publicApiRoutes.includes(pathname)) {
      return response;
    }
    if (!user) {
      return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
    }
    return response;
  }

  // 2. Public Page Handling
  if (isPublicPath(pathname)) {
    if (user && (pathname === "/login" || pathname === "/signup" || pathname === "/reset-password")) {
      const { data: profile } = await supabase
        .from("profiles")
        .select("role")
        .eq("id", user.id)
        .single();
      const role = (profile?.role as Role) || "customer";
      return NextResponse.redirect(new URL(roleHome[role] ?? "/", request.url));
    }
    return response;
  }

  // 3. Authenticated Page Protection
  if (!user) {
    return NextResponse.redirect(new URL("/login", request.url));
  }

  // 4. Role Fetch and UX Routing
  const { data: profile } = await supabase
    .from("profiles")
    .select("role, onboarding_completed_at")
    .eq("id", user.id)
    .single();

  const role = (profile?.role as Role) || "customer";

  // Check onboarding for customer
  if (
    role === "customer" &&
    !profile?.onboarding_completed_at &&
    pathname.startsWith("/dashboard/customer") &&
    !(
      pathname === "/dashboard/customer/onboarding" ||
      pathname.startsWith("/dashboard/customer/onboarding/")
    )
  ) {
    return NextResponse.redirect(
      new URL("/dashboard/customer/onboarding", request.url)
    );
  }

  if (pathname === "/dashboard") {
    return NextResponse.redirect(new URL(roleHome[role] ?? "/", request.url));
  }

  if (!isAllowedForRole(role, pathname)) {
    return NextResponse.redirect(new URL(roleHome[role] ?? "/", request.url));
  }

  return response;
}

export const config = {
  matcher: ["/((?!_next/static|_next/image|favicon.ico).*)"],
};
