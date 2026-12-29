-- Confirm the actual anonymous PostgREST execution role can probe readiness without private schema access.
BEGIN;
DO $$ BEGIN
 PERFORM set_config('gl_test.health_mac',(SELECT encode(extensions.hmac(convert_to('grantlattice-health-v1','UTF8'),secret,'sha256'),'hex') FROM grantlattice.runtime_secrets WHERE name='staging-v1'),true);
END $$;
SET LOCAL ROLE anon;
DO $$ BEGIN
 IF public.gl_pipeline_status(current_setting('gl_test.health_mac'))->>'version' IS DISTINCT FROM '20261228000400' THEN RAISE EXCEPTION 'Health probe failed'; END IF;
 IF public.gl_pipeline_status(repeat('0',64)) IS NOT NULL THEN RAISE EXCEPTION 'Invalid MAC accepted'; END IF;
 IF has_schema_privilege('anon','grantlattice','USAGE') THEN RAISE EXCEPTION 'Private schema exposed'; END IF;
END $$;
ROLLBACK;
SELECT 'PASS: anonymous readiness probe, invalid HMAC rejection, private schema remains inaccessible' AS result;
