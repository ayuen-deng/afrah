"use client";

import * as React from "react";
import { ChevronDown, Menu, Shuffle } from "lucide-react";
import { useRouter } from "next/navigation";

import { cn } from "@/lib/cn";
import { NotificationBellMenu } from "@/components/notifications/NotificationsCenter";
import {
  roleHome,
  roleLabels,
  roleSwitcherOptions,
  type Role,
} from "@/lib/roles";
import { getNotificationRoleKeyFromLabel } from "@/lib/notifications";
import { createClient } from "@/lib/supabase/client";

export type TopNavProps = {
  breadcrumb?: string[];
  user: { name: string; initials: string };
  roleLabel?: string;
  onMenuClick?: () => void;
  onNotificationsClick?: () => void;
};

export function TopNav({
  breadcrumb = [],
  user,
  roleLabel,
  onMenuClick,
}: TopNavProps) {
  const router = useRouter();
  const [open, setOpen] = React.useState(false);
  const [switchingRole, setSwitchingRole] = React.useState<Role | null>(null);
  const [isLocalHost, setIsLocalHost] = React.useState(() => {
    if (typeof window === "undefined") {
      return false;
    }
    return window.location.hostname === "localhost" || window.location.hostname === "127.0.0.1";
  });

  const notificationRoleKey = getNotificationRoleKeyFromLabel(roleLabel) ?? "customer";

  React.useEffect(() => {
    setIsLocalHost(
      window.location.hostname === "localhost" || window.location.hostname === "127.0.0.1"
    );
  }, []);

  const showRoleSwitcher = process.env.NODE_ENV !== "production" || isLocalHost;

  const handleSwitchRole = async (role: Role) => {
    setSwitchingRole(role);
    try {
      const supabase = createClient();
      // In dev/test environments, sign in as the dedicated seed test account for that role
      const testEmail = `dev_${role}@afrahmedia.ug`;
      const testPassword = "Password123!";

      const { error } = await supabase.auth.signInWithPassword({
        email: testEmail,
        password: testPassword,
      });

      if (error) {
        console.warn(`Could not sign in as ${testEmail}:`, error.message);
      }

      setOpen(false);
      router.push(roleHome[role]);
      router.refresh();
    } finally {
      setSwitchingRole(null);
    }
  };

  return (
    <header className="flex items-center justify-between gap-3 border-b border-gray-200 bg-white px-6 py-4">
      <div className="min-w-0 text-sm text-gray-500">
        {onMenuClick ? (
          <button
            type="button"
            onClick={onMenuClick}
            className="mr-3 inline-flex h-10 w-10 items-center justify-center rounded-lg text-gray-600 hover:bg-gray-50 md:hidden"
            aria-label="Open menu"
          >
            <Menu className="h-5 w-5" />
          </button>
        ) : null}
        <span className="font-semibold text-gray-900">Afrah</span>
        {breadcrumb.length ? (
          <span className="mx-2 text-gray-400">/</span>
        ) : null}
        {breadcrumb.join(" / ")}
      </div>

      <div className="flex items-center gap-4">
        {showRoleSwitcher ? (
          <div className="relative">
            <button
              type="button"
              onClick={() => setOpen((prev) => !prev)}
              disabled={Boolean(switchingRole)}
              className="inline-flex items-center gap-2 rounded-lg border border-dashed border-primary/40 bg-primary/5 px-2.5 py-1.5 text-xs font-medium text-primary hover:bg-primary/10"
              title="Test role switcher (local/dev only)"
            >
              <Shuffle className="h-3.5 w-3.5" />
              <span>{roleLabel ?? "Switch Role"}</span>
              <ChevronDown className="h-3.5 w-3.5 text-primary/70" />
            </button>

            {open ? (
              <div className="absolute right-0 z-50 mt-2 w-56 rounded-xl border border-gray-200 bg-white py-1 shadow-lg">
                <div className="border-b border-gray-100 px-3 py-1.5 text-[11px] font-semibold uppercase text-gray-400">
                  Switch Role (Dev / Test)
                </div>
                {roleSwitcherOptions.map((opt) => (
                  <button
                    key={opt.role}
                    type="button"
                    onClick={() => handleSwitchRole(opt.role)}
                    className={cn(
                      "flex w-full items-center justify-between px-3 py-1.5 text-left text-xs hover:bg-gray-50",
                      opt.label === roleLabel
                        ? "font-semibold text-primary"
                        : "text-gray-700"
                    )}
                  >
                    <span>{opt.label}</span>
                    <span className="text-[10px] text-gray-400">
                      {opt.role}
                    </span>
                  </button>
                ))}
              </div>
            ) : null}
          </div>
        ) : null}

        <NotificationBellMenu roleKey={notificationRoleKey} />

        <div className="flex items-center gap-2">
          <div className="flex h-9 w-9 items-center justify-center rounded-full bg-primary/10 text-sm font-semibold text-primary">
            {user.initials}
          </div>
          <div className="hidden text-left md:block">
            <div className="text-sm font-medium text-gray-900">{user.name}</div>
            <div className="text-xs text-gray-500">
              {roleLabel ?? roleLabels.customer}
            </div>
          </div>
        </div>
      </div>
    </header>
  );
}
