BEGIN;
SELECT plan(7);

-- Test 1: employees table has RLS enabled
SELECT ok(
  (SELECT rowsecurity FROM pg_tables WHERE schemaname = 'public' AND tablename = 'employees'),
  'employees table has RLS enabled'
);

-- Test 2: leave_requests table has RLS enabled
SELECT ok(
  (SELECT rowsecurity FROM pg_tables WHERE schemaname = 'public' AND tablename = 'leave_requests'),
  'leave_requests table has RLS enabled'
);

-- Test 3: attendance table has RLS enabled
SELECT ok(
  (SELECT rowsecurity FROM pg_tables WHERE schemaname = 'public' AND tablename = 'attendance'),
  'attendance table has RLS enabled'
);

-- Test 4: assets table has RLS enabled
SELECT ok(
  (SELECT rowsecurity FROM pg_tables WHERE schemaname = 'public' AND tablename = 'assets'),
  'assets table has RLS enabled'
);

-- Test 5: screen_faults table has RLS enabled
SELECT ok(
  (SELECT rowsecurity FROM pg_tables WHERE schemaname = 'public' AND tablename = 'screen_faults'),
  'screen_faults table has RLS enabled'
);

-- Test 6: maintenance_logs table has RLS enabled
SELECT ok(
  (SELECT rowsecurity FROM pg_tables WHERE schemaname = 'public' AND tablename = 'maintenance_logs'),
  'maintenance_logs table has RLS enabled'
);

-- Test 7: assign_fault_to_technician RPC exists
SELECT has_function(
  'public',
  'assign_fault_to_technician',
  ARRAY['uuid', 'uuid']
);

SELECT * FROM finish();
ROLLBACK;
