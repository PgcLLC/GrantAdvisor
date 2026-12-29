-- Anonymous health probe must not receive USAGE on the private grantlattice schema.
-- This wrapper only returns the non-sensitive readiness marker for a valid HMAC.
BEGIN;
ALTER FUNCTION public.gl_pipeline_status(text) SECURITY DEFINER;
REVOKE ALL ON FUNCTION public.gl_pipeline_status(text) FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION public.gl_pipeline_status(text) TO anon,authenticated;
NOTIFY pgrst,'reload schema';
COMMIT;
