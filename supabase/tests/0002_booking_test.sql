BEGIN;
SELECT plan(6);

-- Test 1: Screens table has RLS enabled
SELECT ok(
  (
    SELECT rowsecurity
    FROM pg_tables
    WHERE schemaname = 'public'
      AND tablename = 'screens'
  ),
  'screens table has RLS enabled'
);

-- Test 2: Bookings table has RLS enabled
SELECT ok(
  (
    SELECT rowsecurity
    FROM pg_tables
    WHERE schemaname = 'public'
      AND tablename = 'bookings'
  ),
  'bookings table has RLS enabled'
);

-- Test 3: Invoices table has RLS enabled
SELECT ok(
  (
    SELECT rowsecurity
    FROM pg_tables
    WHERE schemaname = 'public'
      AND tablename = 'invoices'
  ),
  'invoices table has RLS enabled'
);

-- Test 4: Webhook events table has RLS enabled
SELECT ok(
  (
    SELECT rowsecurity
    FROM pg_tables
    WHERE schemaname = 'public'
      AND tablename = 'webhook_events'
  ),
  'webhook_events table has RLS enabled'
);

-- Test 5: Verify double-booking exclusion constraint exists on public.bookings
SELECT ok(
  (
    SELECT count(*) = 1
    FROM pg_constraint
    WHERE conname = 'exclude_double_booking'
  ),
  'Exclusion constraint exclude_double_booking exists on bookings'
);

-- Test 6: Verify RPC create_booking_hold exists
SELECT has_function(
  'public',
  'create_booking_hold',
  ARRAY['uuid', 'timestamptz', 'timestamptz', 'bigint', 'numeric', 'numeric', 'bigint', 'bigint', 'bigint', 'text']
);

SELECT * FROM finish();
ROLLBACK;
