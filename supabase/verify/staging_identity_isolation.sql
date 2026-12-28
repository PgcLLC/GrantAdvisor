-- Staging only. Synthetic fixtures are transaction-local and always rolled back.
BEGIN;
INSERT INTO auth.users(id,aud,role,email,email_confirmed_at,created_at,updated_at) VALUES
 ('d0000000-0000-4000-8000-000000000001','authenticated','authenticated','gl-isolation-a@fixture.invalid',now(),now(),now()),
 ('d0000000-0000-4000-8000-000000000002','authenticated','authenticated','gl-isolation-b@fixture.invalid',now(),now(),now());
INSERT INTO grantlattice.users(id,auth_user_id,email,name) VALUES
 ('a0000000-0000-4000-8000-000000000001','d0000000-0000-4000-8000-000000000001','gl-isolation-a@fixture.invalid','Synthetic A'),
 ('a0000000-0000-4000-8000-000000000002','d0000000-0000-4000-8000-000000000002','gl-isolation-b@fixture.invalid','Synthetic B');
INSERT INTO grantlattice.tenants(id,name,legal_type,geography,mission) VALUES
 ('b0000000-0000-4000-8000-000000000001','Fixture tenant A','Nonprofit','US','Test only'),
 ('b0000000-0000-4000-8000-000000000002','Fixture tenant B','Nonprofit','US','Test only');
INSERT INTO grantlattice.memberships(tenant_id,user_id,role) VALUES
 ('b0000000-0000-4000-8000-000000000001','a0000000-0000-4000-8000-000000000001','owner'),
 ('b0000000-0000-4000-8000-000000000002','a0000000-0000-4000-8000-000000000002','viewer');
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims','{"sub":"d0000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
DO $$ DECLARE ctx jsonb; BEGIN
 ctx:=public.gl_session_context();
 IF ctx IS NULL OR ctx->>'name'<>'Synthetic A' OR jsonb_array_length(ctx->'memberships')<>1 OR ctx#>>'{memberships,0,id}'<>'b0000000-0000-4000-8000-000000000001' OR ctx#>>'{memberships,0,role}'<>'owner' THEN RAISE EXCEPTION 'Identity A isolation failed'; END IF;
END $$;
SELECT set_config('request.jwt.claims','{"sub":"d0000000-0000-4000-8000-000000000002","role":"authenticated"}',true);
DO $$ DECLARE ctx jsonb; BEGIN
 ctx:=public.gl_session_context();
 IF ctx IS NULL OR ctx->>'name'<>'Synthetic B' OR jsonb_array_length(ctx->'memberships')<>1 OR ctx#>>'{memberships,0,id}'<>'b0000000-0000-4000-8000-000000000002' OR ctx#>>'{memberships,0,role}'<>'viewer' THEN RAISE EXCEPTION 'Identity B isolation failed'; END IF;
END $$;
RESET ROLE;
UPDATE grantlattice.users SET disabled_at=now() WHERE id='a0000000-0000-4000-8000-000000000002';
SET LOCAL ROLE authenticated;
DO $$ BEGIN IF public.gl_session_context() IS NOT NULL THEN RAISE EXCEPTION 'Disabled identity was allowed'; END IF; END $$;
SELECT set_config('request.jwt.claims','{"sub":"d0000000-0000-4000-8000-000000000003","role":"authenticated"}',true);
DO $$ BEGIN IF public.gl_session_context() IS NOT NULL THEN RAISE EXCEPTION 'Unprovisioned identity was allowed'; END IF; END $$;
ROLLBACK;
SELECT 'identity isolation verified; fixtures rolled back' AS result;
