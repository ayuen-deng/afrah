BEGIN;
SELECT plan(6);

-- Test 1: expenses table has RLS enabled
SELECT ok(
  (SELECT rowsecurity FROM pg_tables WHERE schemaname = 'public' AND tablename = 'expenses'),
  'expenses table has RLS enabled'
);

-- Test 2: petty_cash_ledger table has RLS enabled
SELECT ok(
  (SELECT rowsecurity FROM pg_tables WHERE schemaname = 'public' AND tablename = 'petty_cash_ledger'),
  'petty_cash_ledger table has RLS enabled'
);

-- Test 3: payroll_runs table has RLS enabled
SELECT ok(
  (SELECT rowsecurity FROM pg_tables WHERE schemaname = 'public' AND tablename = 'payroll_runs'),
  'payroll_runs table has RLS enabled'
);

-- Test 4: payroll_items table has RLS enabled
SELECT ok(
  (SELECT rowsecurity FROM pg_tables WHERE schemaname = 'public' AND tablename = 'payroll_items'),
  'payroll_items table has RLS enabled'
);

-- Test 5: executive_kpis table has RLS enabled
SELECT ok(
  (SELECT rowsecurity FROM pg_tables WHERE schemaname = 'public' AND tablename = 'executive_kpis'),
  'executive_kpis table has RLS enabled'
);

-- Test 6: approve_expense RPC exists
SELECT has_function(
  'public',
  'approve_expense',
  ARRAY['uuid', 'public.expense_status']
);

SELECT * FROM finish();
ROLLBACK;
