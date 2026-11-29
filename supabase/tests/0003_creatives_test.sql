BEGIN;
SELECT plan(5);

-- Test 1: creatives table has RLS enabled
SELECT ok(
  (
    SELECT rowsecurity
    FROM pg_tables
    WHERE schemaname = 'public'
      AND tablename = 'creatives'
  ),
  'creatives table has RLS enabled'
);

-- Test 2: brand_assets table has RLS enabled
SELECT ok(
  (
    SELECT rowsecurity
    FROM pg_tables
    WHERE schemaname = 'public'
      AND tablename = 'brand_assets'
  ),
  'brand_assets table has RLS enabled'
);

-- Test 3: design_tasks table has RLS enabled
SELECT ok(
  (
    SELECT rowsecurity
    FROM pg_tables
    WHERE schemaname = 'public'
      AND tablename = 'design_tasks'
  ),
  'design_tasks table has RLS enabled'
);

-- Test 4: task_revisions table has RLS enabled
SELECT ok(
  (
    SELECT rowsecurity
    FROM pg_tables
    WHERE schemaname = 'public'
      AND tablename = 'task_revisions'
  ),
  'task_revisions table has RLS enabled'
);

-- Test 5: Verify review_creative function exists
SELECT has_function(
  'public',
  'review_creative',
  ARRAY['uuid', 'public.creative_review_status', 'text', 'text']
);

SELECT * FROM finish();
ROLLBACK;
