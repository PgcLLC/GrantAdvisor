-- Proposed production follow-up; NOT executed or approved. Requires reviewed 001,
-- managed encryption/KMS, runtime roles, isolated storage/scanner and RLS testing.
BEGIN;
ALTER TABLE document_versions ADD COLUMN filename text;
ALTER TABLE document_versions ADD COLUMN mime text;
ALTER TABLE document_versions ADD COLUMN byte_size bigint CHECK(byte_size>=0);
ALTER TABLE documents ADD COLUMN deleted_at timestamptz;
CREATE TABLE knowledge_facts (
  id uuid PRIMARY KEY, tenant_id uuid NOT NULL REFERENCES tenants(id),
  document_version_id uuid NOT NULL, field text NOT NULL, encrypted_value bytea,
  source_line int CHECK(source_line>0), source_locator jsonb,
  state text NOT NULL CHECK(state IN ('proposed','verified','rejected','disputed','superseded','revoked')),
  created_by uuid REFERENCES users(id), created_at timestamptz NOT NULL DEFAULT now(),
  reviewed_by uuid REFERENCES users(id), reviewed_at timestamptz, review_reason text,
  FOREIGN KEY(tenant_id,document_version_id) REFERENCES document_versions(tenant_id,id),
  UNIQUE(tenant_id,document_version_id,field,source_line)
);
CREATE INDEX knowledge_facts_tenant_state ON knowledge_facts(tenant_id,state);
CREATE TABLE source_runs (id uuid PRIMARY KEY,source_id text NOT NULL,started_at timestamptz NOT NULL,completed_at timestamptz,outcome text NOT NULL,checked_count int NOT NULL DEFAULT 0,inserted_count int NOT NULL DEFAULT 0,error_summary text);
CREATE TABLE opportunity_watches (tenant_id uuid REFERENCES tenants(id),opportunity_id uuid REFERENCES opportunities(id),created_by uuid REFERENCES users(id),created_at timestamptz NOT NULL DEFAULT now(),PRIMARY KEY(tenant_id,opportunity_id));
CREATE TABLE funding_alerts (id uuid PRIMARY KEY,tenant_id uuid NOT NULL REFERENCES tenants(id),opportunity_id uuid REFERENCES opportunities(id),kind text NOT NULL,message text NOT NULL,dedupe_key text NOT NULL,created_at timestamptz DEFAULT now(),read_at timestamptz,UNIQUE(tenant_id,dedupe_key));
DO $$ DECLARE t text; BEGIN
  FOREACH t IN ARRAY ARRAY['knowledge_facts','opportunity_watches','funding_alerts'] LOOP
    EXECUTE format('ALTER TABLE %I ENABLE ROW LEVEL SECURITY',t);
    EXECUTE format('ALTER TABLE %I FORCE ROW LEVEL SECURITY',t);
    EXECUTE format('CREATE POLICY tenant_scope ON %I USING (tenant_id = app_tenant_id()) WITH CHECK (tenant_id = app_tenant_id())',t);
  END LOOP;
END $$;
-- Public opportunity snapshots use 001's source_id/external_id/source_version identity.
-- Decide stable catalog identity vs immutable snapshot relation before porting the
-- SQLite adapter; grant references must preserve stable identity across source changes.
-- source_runs must be restricted to source operators and redacted projections;
-- access grants and tenant context are never inferred from model output.
COMMIT;
