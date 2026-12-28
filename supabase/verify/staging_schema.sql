-- Read-only verification. Run using the authenticated database administrator.
-- Expect 27 tables, every row with RLS enabled and forced, no explicit runtime policies,
-- no browser-role grants, and no access via the service-role key.
SELECT
  c.relname AS table_name,
  c.relrowsecurity AS rls_enabled,
  c.relforcerowsecurity AS rls_forced,
  (SELECT count(*) FROM pg_policy p WHERE p.polrelid=c.oid) AS policy_count,
  has_table_privilege('anon',c.oid,'SELECT,INSERT,UPDATE,DELETE') AS anon_can_crud,
  has_table_privilege('authenticated',c.oid,'SELECT,INSERT,UPDATE,DELETE') AS authenticated_can_crud,
  has_table_privilege('service_role',c.oid,'SELECT,INSERT,UPDATE,DELETE') AS service_role_can_crud
FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
WHERE n.nspname='grantlattice' AND c.relkind='r'
ORDER BY c.relname;

SELECT role_name,has_schema_privilege(role_name,'grantlattice','USAGE') AS can_use_schema
FROM (VALUES ('anon'),('authenticated'),('service_role')) AS roles(role_name);

-- Confirm no sample data in the new schema.
SELECT 'users' AS table_name,count(*) AS rows FROM grantlattice.users
UNION ALL SELECT 'tenants',count(*) FROM grantlattice.tenants
UNION ALL SELECT 'documents',count(*) FROM grantlattice.documents
UNION ALL SELECT 'consulting_cases',count(*) FROM grantlattice.consulting_cases;
