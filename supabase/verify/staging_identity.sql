-- Read-only privilege checks; expected values: true,true,true,true,true.
SELECT
  NOT has_function_privilege('anon','public.gl_session_context()','EXECUTE') AS anonymous_identity_denied,
  has_function_privilege('authenticated','public.gl_session_context()','EXECUTE') AS authenticated_wrapper_allowed,
  NOT has_function_privilege('service_role','public.gl_session_context()','EXECUTE') AS service_role_wrapper_denied,
  has_function_privilege('anon','public.gl_foundation_status()','EXECUTE') AS health_marker_allowed,
  NOT EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
     WHERE n.nspname='grantlattice' AND c.relkind='r' AND
       (NOT c.relrowsecurity OR NOT c.relforcerowsecurity OR
        has_table_privilege('authenticated',c.oid,'SELECT,INSERT,UPDATE,DELETE') OR
        has_table_privilege('anon',c.oid,'SELECT,INSERT,UPDATE,DELETE') OR
        has_table_privilege('service_role',c.oid,'SELECT,INSERT,UPDATE,DELETE'))) AS tables_still_private;
