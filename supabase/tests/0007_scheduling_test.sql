BEGIN;
SELECT plan(6);

-- Test 1: playlists table has RLS enabled
SELECT ok(
  (SELECT rowsecurity FROM pg_tables WHERE schemaname = 'public' AND tablename = 'playlists'),
  'playlists table has RLS enabled'
);

-- Test 2: playlist_items table has RLS enabled
SELECT ok(
  (SELECT rowsecurity FROM pg_tables WHERE schemaname = 'public' AND tablename = 'playlist_items'),
  'playlist_items table has RLS enabled'
);

-- Test 3: playout_schedules table has RLS enabled
SELECT ok(
  (SELECT rowsecurity FROM pg_tables WHERE schemaname = 'public' AND tablename = 'playout_schedules'),
  'playout_schedules table has RLS enabled'
);

-- Test 4: play_logs table has RLS enabled
SELECT ok(
  (SELECT rowsecurity FROM pg_tables WHERE schemaname = 'public' AND tablename = 'play_logs'),
  'play_logs table has RLS enabled'
);

-- Test 5: pop_certificates table has RLS enabled
SELECT ok(
  (SELECT rowsecurity FROM pg_tables WHERE schemaname = 'public' AND tablename = 'pop_certificates'),
  'pop_certificates table has RLS enabled'
);

-- Test 6: log_playout_event RPC exists
SELECT has_function(
  'public',
  'log_playout_event',
  ARRAY['uuid', 'uuid', 'uuid', 'integer', 'public.play_status', 'text', 'text']
);

SELECT * FROM finish();
ROLLBACK;
