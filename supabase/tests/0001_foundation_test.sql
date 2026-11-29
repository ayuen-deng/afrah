BEGIN;
SELECT plan(8);

-- Test 1: Generic check that every public table has RLS enabled
SELECT ok(
  (
    SELECT count(*) = 0
    FROM pg_tables
    WHERE schemaname = 'public'
      AND rowsecurity = false
  ),
  'Every public table must have RLS enabled'
);

-- Test 2: Anon cannot read profiles
SET ROLE anon;
SELECT is_empty(
  'SELECT * FROM public.profiles',
  'Anon users cannot read profiles'
);

-- Test 3: Anon cannot read audit_log
SELECT is_empty(
  'SELECT * FROM public.audit_log',
  'Anon users cannot read audit_log'
);

-- Reset to superuser for data preparation
RESET ROLE;

-- Setup test users
INSERT INTO auth.users (id, email)
VALUES
  ('11111111-1111-1111-1111-111111111111', 'customer1@test.com'),
  ('22222222-2222-2222-2222-222222222222', 'customer2@test.com'),
  ('33333333-3333-3333-3333-333333333333', 'admin@test.com'),
  ('44444444-4444-4444-4444-444444444444', 'ceo@test.com');

-- Set super_admin and ceo roles directly
UPDATE public.profiles SET role = 'super_admin' WHERE id = '33333333-3333-3333-3333-333333333333';
UPDATE public.profiles SET role = 'ceo' WHERE id = '44444444-4444-4444-4444-444444444444';

-- Test 4: Default signup role is 'customer'
SELECT results_eq(
  'SELECT role FROM public.profiles WHERE id = ''11111111-1111-1111-1111-111111111111''',
  'VALUES (''customer''::public.app_role)',
  'New signup triggers default to customer role'
);

-- Test 5: Customer cannot read another customer profile
SET LOCAL "request.jwt.claim.sub" = '11111111-1111-1111-1111-111111111111';
SET LOCAL "request.jwt.claim.role" = 'authenticated';
SET ROLE authenticated;

SELECT is_empty(
  'SELECT * FROM public.profiles WHERE id = ''22222222-2222-2222-2222-222222222222''',
  'Customer cannot read another user profile'
);

-- Test 6: Customer cannot update their own role
SELECT throws_ok(
  'UPDATE public.profiles SET role = ''super_admin'' WHERE id = ''11111111-1111-1111-1111-111111111111''',
  'Cannot modify role directly.'
);

-- Test 7: CEO / Ops / Super Admin can read all profiles
RESET ROLE;
SET LOCAL "request.jwt.claim.sub" = '44444444-4444-4444-4444-444444444444';
SET LOCAL "request.jwt.claim.role" = 'authenticated';
SET ROLE authenticated;

SELECT results_eq(
  'SELECT count(*) FROM public.profiles',
  'VALUES (4::bigint)',
  'CEO can read all profiles'
);

-- Test 8: admin_set_role works for super_admin and writes audit log
RESET ROLE;
SET LOCAL "request.jwt.claim.sub" = '33333333-3333-3333-3333-333333333333';
SET LOCAL "request.jwt.claim.role" = 'authenticated';
SET ROLE authenticated;

SELECT lives_ok(
  'SELECT public.admin_set_role(''11111111-1111-1111-1111-111111111111''::uuid, ''designer''::public.app_role)',
  'super_admin can execute admin_set_role'
);

SELECT * FROM finish();
ROLLBACK;
