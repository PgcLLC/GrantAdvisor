-- Proposed PostgreSQL Phase 0 production foundation; NOT executed locally.
-- Use a non-owner runtime role without BYPASSRLS. In each transaction, the API
-- verifies membership, then sets LOCAL app.tenant_id and app.actor_id via set_config.
-- RLS is defense in depth, not a replacement for object-level authorization.
BEGIN;
CREATE TABLE users (id uuid PRIMARY KEY, external_identity text UNIQUE NOT NULL, email text UNIQUE NOT NULL, name text NOT NULL, created_at timestamptz NOT NULL DEFAULT now());
CREATE TABLE tenants (id uuid PRIMARY KEY, name text NOT NULL, created_at timestamptz NOT NULL DEFAULT now());
CREATE TABLE memberships (tenant_id uuid REFERENCES tenants(id), user_id uuid REFERENCES users(id), role text NOT NULL CHECK(role IN ('owner','manager','reviewer','viewer')), PRIMARY KEY(tenant_id,user_id));
CREATE TABLE org_profile_versions (id uuid PRIMARY KEY, tenant_id uuid NOT NULL REFERENCES tenants(id), version integer NOT NULL CHECK(version>0), legal_type text, geography text, mission text, currency char(3), created_at timestamptz DEFAULT now(), created_by uuid REFERENCES users(id), UNIQUE(tenant_id,version), UNIQUE(tenant_id,id));
CREATE TABLE opportunities (id uuid PRIMARY KEY, source_id text NOT NULL, external_id text NOT NULL, source_version text NOT NULL, source_url text, retrieved_at timestamptz NOT NULL, title text NOT NULL, funder text NOT NULL, deadline timestamptz, source_timezone text, amount numeric(18,2), currency char(3), UNIQUE(source_id,external_id,source_version));
CREATE TABLE grants (id uuid PRIMARY KEY, tenant_id uuid NOT NULL REFERENCES tenants(id), opportunity_id uuid REFERENCES opportunities(id), stage text NOT NULL, version integer NOT NULL DEFAULT 1, created_at timestamptz DEFAULT now(), UNIQUE(tenant_id,id));
CREATE TABLE documents (id uuid PRIMARY KEY, tenant_id uuid NOT NULL REFERENCES tenants(id), title text NOT NULL, classification text NOT NULL, UNIQUE(tenant_id,id));
CREATE TABLE document_versions (id uuid PRIMARY KEY, tenant_id uuid NOT NULL, document_id uuid NOT NULL, version integer NOT NULL, object_key text NOT NULL, sha256 text NOT NULL, scan_status text NOT NULL, created_at timestamptz DEFAULT now(), UNIQUE(tenant_id,id), UNIQUE(tenant_id,document_id,version), FOREIGN KEY(tenant_id,document_id) REFERENCES documents(tenant_id,id));
CREATE TABLE audit_events (id uuid PRIMARY KEY, tenant_id uuid REFERENCES tenants(id), actor_id uuid REFERENCES users(id), action text NOT NULL, resource_id uuid, occurred_at timestamptz NOT NULL DEFAULT now(), metadata jsonb NOT NULL DEFAULT '{}'::jsonb);
CREATE TABLE enquiries (id uuid PRIMARY KEY, tenant_id uuid NOT NULL REFERENCES tenants(id), customer_id uuid REFERENCES users(id), consultant_id uuid REFERENCES users(id), service text NOT NULL, message text NOT NULL, status text NOT NULL, shared_grant_id uuid, consent_at timestamptz NOT NULL, UNIQUE(tenant_id,id), FOREIGN KEY(tenant_id,shared_grant_id) REFERENCES grants(tenant_id,id));
CREATE TABLE engagement_access_grants (id uuid PRIMARY KEY, tenant_id uuid NOT NULL, enquiry_id uuid NOT NULL, grant_id uuid NOT NULL, consultant_id uuid REFERENCES users(id), permission text NOT NULL CHECK(permission='grant_summary'), granted_at timestamptz NOT NULL, expires_at timestamptz NOT NULL, revoked_at timestamptz, FOREIGN KEY(tenant_id,enquiry_id) REFERENCES enquiries(tenant_id,id), FOREIGN KEY(tenant_id,grant_id) REFERENCES grants(tenant_id,id));
CREATE TABLE outbox (id uuid PRIMARY KEY, tenant_id uuid REFERENCES tenants(id), event_type text NOT NULL, aggregate_id uuid NOT NULL, schema_version int NOT NULL, payload jsonb NOT NULL, occurred_at timestamptz DEFAULT now(), published_at timestamptz);
CREATE FUNCTION app_tenant_id() RETURNS uuid LANGUAGE sql STABLE AS $$ SELECT nullif(current_setting('app.tenant_id',true),'')::uuid $$;
CREATE FUNCTION app_actor_id() RETURNS uuid LANGUAGE sql STABLE AS $$ SELECT nullif(current_setting('app.actor_id',true),'')::uuid $$;
DO $$ DECLARE t text; BEGIN
  FOREACH t IN ARRAY ARRAY['org_profile_versions','grants','documents','document_versions','audit_events','enquiries','engagement_access_grants','outbox'] LOOP
    EXECUTE format('ALTER TABLE %I ENABLE ROW LEVEL SECURITY',t);
    EXECUTE format('ALTER TABLE %I FORCE ROW LEVEL SECURITY',t);
    EXECUTE format('CREATE POLICY tenant_scope ON %I USING (tenant_id = app_tenant_id()) WITH CHECK (tenant_id = app_tenant_id())',t);
  END LOOP;
END $$;
-- Deliberately no cross-tenant RLS policy for consultants yet. Implement a narrowly
-- scoped, separately reviewed projection/authorization query, not tenant impersonation.
-- Identity and membership lookup permissions also require role/grant provisioning
-- after managed identity selection. Do not use migration owner for runtime.
CREATE INDEX grants_tenant_idx ON grants(tenant_id);
CREATE INDEX audit_tenant_idx ON audit_events(tenant_id,occurred_at);
COMMIT;
