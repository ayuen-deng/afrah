import { createClient } from "@/lib/supabase/client";

export interface ScreenAsset {
  id: string;
  name: string;
  location: string;
  city: string;
  lat: number;
  lng: number;
  size: string;
  resolution: string;
  price_per_hour: number;
  location_type: string;
  status: "available" | "maintenance" | "offline";
  uptime_pct: number;
  image_url: string | null;
}

export async function getActiveScreens(): Promise<ScreenAsset[]> {
  const supabase = createClient();
  const { data, error } = await supabase
    .from("screens")
    .select("*")
    .eq("is_active", true);

  if (error || !data) {
    return [];
  }

  return data as ScreenAsset[];
}

export async function getScreenById(id: string): Promise<ScreenAsset | null> {
  const supabase = createClient();
  const { data, error } = await supabase
    .from("screens")
    .select("*")
    .eq("id", id)
    .single();

  if (error || !data) {
    return null;
  }

  return data as ScreenAsset;
}
