-- Staging identity boundary. Apply only after the private foundation is verified.
-- No table grants, public data access, signup, bootstrap users, or client mutations.
BEGIN;

-- Executes with the migration owner's privileges, but the private schema is not
-- exposed through PostgREST. No input arguments: identity comes from the JWT.
CREATE FUNCTION grantlattice.session_context()
RETURNS jsonb
LANGUAGE sql
STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT pg_catalog.jsonb_build_object(
    'auth_user_id',u.auth_user_id,'id',u.id,'name',u.name,
    'platform_role',u.platform_role,'memberships',COALESCE((
      SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('id',t.id,'name',t.name,'role',m.role) ORDER BY t.id)
      FROM grantlattice.memberships m
      JOIN grantlattice.tenants t ON t.id=m.tenant_id
      WHERE m.user_id=u.id
    ),'[]'::jsonb)
  )
  FROM grantlattice.users u
  WHERE auth.role()='authenticated' AND auth.uid() IS NOT NULL
    AND u.auth_user_id=auth.uid() AND u.disabled_at IS NULL;
$$;
REVOKE ALL ON FUNCTION grantlattice.session_context() FROM PUBLIC, anon, authenticated, service_role;
GRANT USAGE ON SCHEMA grantlattice TO authenticated;
GRANT EXECUTE ON FUNCTION grantlattice.session_context() TO authenticated;

-- Only invoker wrappers are exposed. The private function itself is not an API.
CREATE FUNCTION public.gl_session_context()
RETURNS jsonb LANGUAGE sql STABLE SECURITY INVOKER SET search_path = ''
AS $$ SELECT grantlattice.session_context(); $$;
REVOKE ALL ON FUNCTION public.gl_session_context() FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.gl_session_context() TO authenticated;

-- Intentionally public, non-sensitive migration marker, no table access.
CREATE FUNCTION public.gl_foundation_status()
RETURNS jsonb LANGUAGE sql STABLE SECURITY INVOKER SET search_path = ''
AS $$ SELECT pg_catalog.jsonb_build_object('status','ok','version','20261228000200'); $$;
REVOKE ALL ON FUNCTION public.gl_foundation_status() FROM PUBLIC, anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.gl_foundation_status() TO anon, authenticated;

NOTIFY pgrst, 'reload schema';
COMMIT;
