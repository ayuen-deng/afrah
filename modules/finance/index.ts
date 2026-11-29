import { createClient } from "@/lib/supabase/client";

export interface PesapalOrderRequest {
  bookingId: string;
  amount: number;
  email: string;
  phone: string;
  description: string;
}

export interface PesapalOrderResponse {
  orderTrackingId: string;
  merchantReference: string;
  redirectUrl: string;
}

export interface ExpenseRecord {
  id?: string;
  category:
    | "screen_maintenance"
    | "electricity"
    | "internet"
    | "office_supplies"
    | "marketing"
    | "legal_and_compliance"
    | "transport"
    | "miscellaneous";
  description: string;
  amount: number; // UGX integer
  vendor_name: string;
  invoice_number?: string;
  receipt_url?: string;
  status?: "pending_approval" | "approved" | "rejected" | "paid";
  submitted_by?: string;
  approved_by?: string;
  approved_at?: string;
  paid_at?: string;
  notes?: string;
}

export interface PettyCashRecord {
  id?: string;
  transaction_type: "disbursement" | "replenishment";
  amount: number; // UGX integer
  balance_after?: number; // UGX integer
  reason: string;
  receipt_url?: string;
}

export async function initiatePesapalPayment(
  req: PesapalOrderRequest
): Promise<{ ok: boolean; data?: PesapalOrderResponse; error?: string }> {
  // In staging/dev or until live Pesapal credentials are added, provide structured transaction reference
  const merchantReference = `AFR-${Date.now()}`;
  const orderTrackingId = `PESA-${Math.random().toString(36).substring(2, 9).toUpperCase()}`;

  // Redirect link to Pesapal Iframe / Gateway
  const redirectUrl = `https://pay.pesapal.com/iframe/PesapalIframe3/Index?OrderTrackingId=${orderTrackingId}`;

  return {
    ok: true,
    data: {
      orderTrackingId,
      merchantReference,
      redirectUrl,
    },
  };
}

export async function processPaymentConfirmation(
  bookingId: string,
  trackingId: string,
  merchantRef: string,
  method: "pesapal" | "mtn_momo" | "airtel_money" = "pesapal"
): Promise<{ ok: boolean; data?: any; error?: string }> {
  const supabase = createClient();

  const { data, error } = await supabase.rpc("confirm_booking_payment", {
    p_booking_id: bookingId,
    p_method: method,
    p_tracking_id: trackingId,
    p_merchant_ref: merchantRef,
  });

  if (error || !data) {
    return { ok: false, error: error?.message || "Payment confirmation failed." };
  }

  return { ok: true, data };
}

export async function submitExpense(
  expense: ExpenseRecord
): Promise<{ ok: boolean; data?: any; error?: string }> {
  const supabase = createClient();
  const { data: userRes, error: userErr } = await supabase.auth.getUser();

  if (userErr || !userRes.user) {
    return { ok: false, error: "Unauthenticated. Please log in." };
  }

  const { data, error } = await supabase
    .from("expenses")
    .insert({
      category: expense.category,
      description: expense.description,
      amount: Math.round(expense.amount),
      vendor_name: expense.vendor_name,
      invoice_number: expense.invoice_number || null,
      receipt_url: expense.receipt_url || null,
      notes: expense.notes || null,
      submitted_by: userRes.user.id,
      status: "pending_approval",
    })
    .select()
    .single();

  if (error) {
    return { ok: false, error: error.message };
  }

  return { ok: true, data };
}

export async function approveExpense(
  expenseId: string,
  status: "approved" | "rejected" | "paid"
): Promise<{ ok: boolean; data?: any; error?: string }> {
  const supabase = createClient();

  const { data, error } = await supabase.rpc("approve_expense", {
    p_expense_id: expenseId,
    p_status: status,
  });

  if (error) {
    return { ok: false, error: error.message };
  }

  return { ok: true, data };
}

export async function recordPettyCash(
  entry: PettyCashRecord
): Promise<{ ok: boolean; data?: any; error?: string }> {
  const supabase = createClient();
  const { data: userRes, error: userErr } = await supabase.auth.getUser();

  if (userErr || !userRes.user) {
    return { ok: false, error: "Unauthenticated. Please log in." };
  }

  // Calculate current balance
  const { data: latest, error: fetchErr } = await supabase
    .from("petty_cash_ledger")
    .select("balance_after")
    .order("created_at", { ascending: false })
    .limit(1)
    .maybeSingle();

  if (fetchErr) {
    return { ok: false, error: fetchErr.message };
  }

  const prevBalance = latest?.balance_after ? Number(latest.balance_after) : 0;
  const delta = entry.transaction_type === "replenishment" ? entry.amount : -entry.amount;
  const balanceAfter = prevBalance + delta;

  if (balanceAfter < 0) {
    return { ok: false, error: "Insufficient petty cash balance." };
  }

  const { data, error } = await supabase
    .from("petty_cash_ledger")
    .insert({
      transaction_type: entry.transaction_type,
      amount: Math.round(entry.amount),
      balance_after: balanceAfter,
      reason: entry.reason,
      receipt_url: entry.receipt_url || null,
      recorded_by: userRes.user.id,
    })
    .select()
    .single();

  if (error) {
    return { ok: false, error: error.message };
  }

  return { ok: true, data };
}
