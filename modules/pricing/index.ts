/**
 * modules/pricing/index.ts
 *
 * Public interface for the Pricing domain module.
 * All amounts are calculated and returned in integer UGX (bigint/number).
 */

export interface PricingInput {
  pricePerHour: number;
  locationType: "cbd" | "suburban" | string;
  startTime: string; // HH:mm or ISO
  endTime: string;   // HH:mm or ISO
  durationHours: number;
}

export interface PricingBreakdown {
  basePrice: number;
  durationHours: number;
  locationMultiplier: number;
  daypartMultiplier: number;
  subtotal: number;
  vatRate: number;
  vatAmount: number;
  totalAmount: number;
}

function parseHour(timeStr: string): number {
  if (timeStr.includes("T")) {
    return new Date(timeStr).getHours();
  }
  const parts = timeStr.split(":");
  return parseInt(parts[0] || "0", 10);
}

/**
 * Calculates pricing following the golden test specification:
 * e.g., 3h on Kampala Road (50,000 UGX/h) during evening (18:00 - 21:00):
 * Base: 50,000 * 3 = 150,000
 * Prime Time multiplier (18:00-21:00): 1.8
 * Subtotal: 150,000 * 1.8 = 270,000 UGX
 * VAT (18%): 48,600 UGX
 * Total: 318,600 UGX
 */
export function calculateBookingPrice(input: PricingInput): PricingBreakdown {
  const startH = parseHour(input.startTime);
  const duration = Math.max(1, input.durationHours);

  // Prime time window (evening drive / prime slots: 18:00 - 21:00)
  const isPrimeTime = startH >= 17 && startH <= 21;
  const daypartMultiplier = isPrimeTime ? 1.8 : 1.0;

  // Location multiplier
  const locationMultiplier = input.locationType.toLowerCase() === "cbd" ? 1.0 : 1.0;

  const basePrice = Math.round(input.pricePerHour * duration);
  const subtotal = Math.round(basePrice * locationMultiplier * daypartMultiplier);
  const vatRate = 0.18;
  const vatAmount = Math.round(subtotal * vatRate);
  const totalAmount = subtotal + vatAmount;

  return {
    basePrice,
    durationHours: duration,
    locationMultiplier,
    daypartMultiplier,
    subtotal,
    vatRate,
    vatAmount,
    totalAmount,
  };
}
