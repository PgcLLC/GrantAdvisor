import {test} from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
const sql=readFileSync(new URL('../supabase/migrations/20261228000100_grantlattice_private_foundation.sql',import.meta.url),'utf8');
const verifier=readFileSync(new URL('../supabase/verify/staging_schema.sql',import.meta.url),'utf8');
test('Supabase foundation declares the complete server-private schema without demo rows',()=>{
 const tables=[...sql.matchAll(/^CREATE TABLE grantlattice\.(\w+)\s*\(/gm)].map(m=>m[1]);
 assert.equal(tables.length,27);assert.equal(new Set(tables).size,27);
 for(const name of ['users','tenants','memberships','documents','document_versions','knowledge_facts','opportunities','grants','proposal_workspaces','proposal_versions','proposal_decisions','award_workspaces','award_events','consulting_cases','consulting_case_events','consulting_document_scopes','outbox'])assert.ok(tables.includes(name),name);
 assert.match(sql,/^BEGIN;/m);assert.match(sql,/^COMMIT;/m);
 assert.match(sql,/^CREATE SCHEMA grantlattice;/m);
 assert.match(sql,/REFERENCES auth\.users\(id\)/);
 assert.doesNotMatch(sql,/^\s*(?:INSERT INTO|GRANT\s+|CREATE POLICY|ALTER TABLE auth\.|ALTER TABLE storage\.)/mi);
 assert.match(sql,/ENABLE ROW LEVEL SECURITY/);assert.match(sql,/FORCE ROW LEVEL SECURITY/);
 assert.match(sql,/REVOKE ALL ON ALL TABLES IN SCHEMA grantlattice FROM PUBLIC, anon, authenticated, service_role;/);
 assert.match(sql,/REVOKE ALL ON SCHEMA grantlattice FROM PUBLIC, anon, authenticated, service_role;/);
});
test('tenant and exact version foreign keys prevent cross-workspace references in the migration definition',()=>{
 for(const fragment of [
  'FOREIGN KEY(tenant_id,enquiry_id,consultant_id,customer_id) REFERENCES grantlattice.enquiries(tenant_id,id,consultant_id,customer_id)',
  'FOREIGN KEY(tenant_id,enquiry_id,grant_id,consultant_id) REFERENCES grantlattice.enquiries(tenant_id,id,grant_id,consultant_id)',
  'FOREIGN KEY(tenant_id,proposal_id,version_id) REFERENCES grantlattice.proposal_versions(tenant_id,proposal_id,id)',
  'FOREIGN KEY(tenant_id,document_id,version_id,version,sha256) REFERENCES grantlattice.document_versions(tenant_id,document_id,id,version,sha256)',
  'FOREIGN KEY(tenant_id,case_id) REFERENCES grantlattice.consulting_cases(tenant_id,id)',
  'FOREIGN KEY(tenant_id,award_id) REFERENCES grantlattice.award_workspaces(tenant_id,id)'
 ])assert.ok(sql.includes(fragment),fragment);
 assert.match(verifier,/relrowsecurity/);assert.match(verifier,/relforcerowsecurity/);
 assert.match(verifier,/has_table_privilege\('anon'/);assert.match(verifier,/has_table_privilege\('authenticated'/);assert.match(verifier,/has_table_privilege\('service_role'/);
});
