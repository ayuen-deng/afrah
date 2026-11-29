BEGIN;
SELECT plan(6);

-- Test 1: queries table has RLS enabled
SELECT ok(
  (SELECT rowsecurity FROM pg_tables WHERE schemaname = 'public' AND tablename = 'queries'),
  'queries table has RLS enabled'
);

-- Test 2: visitors table has RLS enabled
SELECT ok(
  (SELECT rowsecurity FROM pg_tables WHERE schemaname = 'public' AND tablename = 'visitors'),
  'visitors table has RLS enabled'
);

-- Test 3: reminders table has RLS enabled
SELECT ok(
  (SELECT rowsecurity FROM pg_tables WHERE schemaname = 'public' AND tablename = 'reminders'),
  'reminders table has RLS enabled'
);

-- Test 4: leads table has RLS enabled
SELECT ok(
  (SELECT rowsecurity FROM pg_tables WHERE schemaname = 'public' AND tablename = 'leads'),
  'leads table has RLS enabled'
);

-- Test 5: quotes table has RLS enabled
SELECT ok(
  (SELECT rowsecurity FROM pg_tables WHERE schemaname = 'public' AND tablename = 'quotes'),
  'quotes table has RLS enabled'
);

-- Test 6: Verify convert_quote_to_booking function exists
SELECT has_function(
  'public',
  'convert_quote_to_booking',
  ARRAY['uuid', 'uuid']
);

SELECT * FROM finish();
ROLLBACK;
