-- GrantLattice Phase 0-4 Supabase schema.
-- Provision on a confirmed EMPTY staging project only. This migration intentionally
-- does NOT seed demo data, expose schemas through the Data API, create runtime
-- credentials, enable client CRUD or modify Supabase-managed auth/storage tables.
-- Runtime adapter and per-role RLS policies are a subsequent reviewed migration.
BEGIN;

CREATE SCHEMA grantlattice;
REVOKE ALL ON SCHEMA grantlattice FROM PUBLIC, anon, authenticated, service_role;
ALTER DEFAULT PRIVILEGES IN SCHEMA grantlattice
  REVOKE ALL ON TABLES FROM PUBLIC, anon, authenticated, service_role;
ALTER DEFAULT PRIVILEGES IN SCHEMA grantlattice
  REVOKE ALL ON SEQUENCES FROM PUBLIC, anon, authenticated, service_role;
ALTER DEFAULT PRIVILEGES IN SCHEMA grantlattice
  REVOKE EXECUTE ON FUNCTIONS FROM PUBLIC, anon, authenticated, service_role;

CREATE TABLE grantlattice.users (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  auth_user_id uuid UNIQUE REFERENCES auth.users(id) ON DELETE SET NULL,
  email text UNIQUE NOT NULL, name text NOT NULL,
  platform_role text CHECK(platform_role IN ('consultant','operator')),
  created_at timestamptz NOT NULL DEFAULT now(), disabled_at timestamptz
);

CREATE TABLE grantlattice.tenants (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), name text NOT NULL,
  legal_type text NOT NULL, geography text NOT NULL, mission text NOT NULL,
  currency char(3) NOT NULL DEFAULT 'USD' CHECK(currency ~ '^[A-Z]{3}$'),
  version integer NOT NULL DEFAULT 1 CHECK(version>0),
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE grantlattice.memberships (
  tenant_id uuid NOT NULL REFERENCES grantlattice.tenants(id),
  user_id uuid NOT NULL REFERENCES grantlattice.users(id),
  role text NOT NULL CHECK(role IN ('owner','manager','reviewer','viewer')),
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY(tenant_id,user_id)
);

CREATE TABLE grantlattice.org_profile_versions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL REFERENCES grantlattice.tenants(id),
  version integer NOT NULL CHECK(version>0),
  sealed_profile text NOT NULL,
  created_by uuid NOT NULL REFERENCES grantlattice.users(id),
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE(tenant_id,id), UNIQUE(tenant_id,version)
);

CREATE TABLE grantlattice.opportunities (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  source_id text NOT NULL, external_id text NOT NULL,
  source_kind text NOT NULL CHECK(source_kind IN ('official','synthetic')),
  source_url text, title text NOT NULL, funder text NOT NULL,
  sector text, geography text, amount numeric(18,2) CHECK(amount>=0),
  currency char(3) CHECK(currency ~ '^[A-Z]{3}$'),
  deadline date, source_timezone text, applicant_type text, description text,
  status text NOT NULL DEFAULT 'Open', retrieved_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE(source_id,external_id),
  CHECK(source_kind<>'official' OR source_url IS NOT NULL)
);

CREATE TABLE grantlattice.opportunity_versions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  opportunity_id uuid NOT NULL REFERENCES grantlattice.opportunities(id),
  version_hash text NOT NULL CHECK(version_hash ~ '^[0-9a-f]{64}$'),
  retrieved_at timestamptz NOT NULL, source_url text NOT NULL,
  snapshot_json jsonb NOT NULL, UNIQUE(opportunity_id,version_hash)
);

CREATE TABLE grantlattice.grants (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL REFERENCES grantlattice.tenants(id),
  opportunity_id uuid NOT NULL REFERENCES grantlattice.opportunities(id),
  stage text NOT NULL, revision integer NOT NULL DEFAULT 1 CHECK(revision>0),
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE(tenant_id,id), UNIQUE(tenant_id,opportunity_id)
);

CREATE TABLE grantlattice.audit_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid REFERENCES grantlattice.tenants(id),
  actor_id uuid NOT NULL REFERENCES grantlattice.users(id),
  action text NOT NULL, resource_id uuid,
  occurred_at timestamptz NOT NULL DEFAULT now(),
  metadata jsonb NOT NULL DEFAULT '{}'::jsonb
);

CREATE TABLE grantlattice.enquiries (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL REFERENCES grantlattice.tenants(id),
  customer_id uuid NOT NULL REFERENCES grantlattice.users(id),
  consultant_id uuid NOT NULL REFERENCES grantlattice.users(id),
  service text NOT NULL, sealed_message text NOT NULL,
  status text NOT NULL CHECK(status IN ('New','Triaged','Qualified','Accepted','In delivery','Completed','Declined','Cancelled')),
  grant_id uuid, sharing_confirmed_at timestamptz NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE(tenant_id,id),
  UNIQUE(tenant_id,id,consultant_id,customer_id),
  UNIQUE(tenant_id,id,grant_id,consultant_id),
  FOREIGN KEY(tenant_id,grant_id) REFERENCES grantlattice.grants(tenant_id,id)
);

CREATE TABLE grantlattice.engagement_access_grants (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL, enquiry_id uuid NOT NULL, grant_id uuid NOT NULL,
  consultant_id uuid NOT NULL REFERENCES grantlattice.users(id),
  scope text NOT NULL CHECK(scope='grant_summary'),
  granted_at timestamptz NOT NULL DEFAULT now(), expires_at timestamptz NOT NULL,
  revoked_at timestamptz, UNIQUE(enquiry_id,grant_id),
  FOREIGN KEY(tenant_id,enquiry_id,grant_id,consultant_id) REFERENCES grantlattice.enquiries(tenant_id,id,grant_id,consultant_id),
  FOREIGN KEY(tenant_id,grant_id) REFERENCES grantlattice.grants(tenant_id,id),
  CHECK(expires_at>granted_at), CHECK(revoked_at IS NULL OR revoked_at>=granted_at)
);

CREATE TABLE grantlattice.documents (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL REFERENCES grantlattice.tenants(id),
  title text NOT NULL, category text NOT NULL,
  created_by uuid NOT NULL REFERENCES grantlattice.users(id),
  created_at timestamptz NOT NULL DEFAULT now(), deleted_at timestamptz,
  UNIQUE(tenant_id,id)
);

CREATE TABLE grantlattice.document_versions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL, document_id uuid NOT NULL,
  version integer NOT NULL CHECK(version>0),
  filename text NOT NULL, mime text NOT NULL, bytes bigint NOT NULL CHECK(bytes>=0),
  sha256 text NOT NULL CHECK(sha256 ~ '^[0-9a-f]{64}$'),
  processing_status text NOT NULL CHECK(processing_status IN ('pending','text_validated','clean','quarantined','deleted')),
  reason text NOT NULL DEFAULT '',
  object_key text UNIQUE, encryption_key_ref text,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE(tenant_id,id), UNIQUE(tenant_id,document_id,version),
  UNIQUE(tenant_id,document_id,id), UNIQUE(tenant_id,document_id,id,version,sha256),
  FOREIGN KEY(tenant_id,document_id) REFERENCES grantlattice.documents(tenant_id,id),
  CHECK(processing_status NOT IN ('text_validated','clean') OR (object_key IS NOT NULL AND encryption_key_ref IS NOT NULL))
);

CREATE TABLE grantlattice.knowledge_facts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL, document_version_id uuid NOT NULL,
  field text NOT NULL, sealed_value text NOT NULL, source_line integer CHECK(source_line>0),
  source_locator jsonb,
  state text NOT NULL CHECK(state IN ('proposed','verified','rejected','disputed','superseded','revoked')),
  created_by uuid NOT NULL REFERENCES grantlattice.users(id),
  created_at timestamptz NOT NULL DEFAULT now(),
  reviewed_by uuid REFERENCES grantlattice.users(id), reviewed_at timestamptz,
  review_reason text,
  FOREIGN KEY(tenant_id,document_version_id) REFERENCES grantlattice.document_versions(tenant_id,id),
  UNIQUE(tenant_id,document_version_id,field,source_line)
);

CREATE TABLE grantlattice.source_runs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), source text NOT NULL,
  started_at timestamptz NOT NULL, completed_at timestamptz,
  outcome text NOT NULL CHECK(outcome IN ('running','succeeded','partial','failed')),
  checked integer NOT NULL DEFAULT 0 CHECK(checked>=0),
  inserted integer NOT NULL DEFAULT 0 CHECK(inserted>=0),
  error_summary text
);

CREATE TABLE grantlattice.opportunity_watches (
  tenant_id uuid NOT NULL REFERENCES grantlattice.tenants(id),
  opportunity_id uuid NOT NULL REFERENCES grantlattice.opportunities(id),
  created_by uuid NOT NULL REFERENCES grantlattice.users(id),
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY(tenant_id,opportunity_id)
);

CREATE TABLE grantlattice.funding_alerts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL REFERENCES grantlattice.tenants(id),
  opportunity_id uuid NOT NULL REFERENCES grantlattice.opportunities(id),
  kind text NOT NULL, message text NOT NULL, dedupe_key text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(), read_at timestamptz,
  UNIQUE(tenant_id,dedupe_key)
);

CREATE TABLE grantlattice.proposal_workspaces (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL, grant_id uuid NOT NULL,
  revision integer NOT NULL DEFAULT 1 CHECK(revision>0),
  workflow text NOT NULL CHECK(workflow IN ('Draft','In review','Changes requested','Reviewed','Authorized','Submitted')),
  sealed_payload text NOT NULL, created_by uuid NOT NULL REFERENCES grantlattice.users(id),
  updated_by uuid NOT NULL REFERENCES grantlattice.users(id),
  created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now(),
  current_version_id uuid,
  UNIQUE(tenant_id,grant_id), UNIQUE(tenant_id,id),
  FOREIGN KEY(tenant_id,grant_id) REFERENCES grantlattice.grants(tenant_id,id)
);

CREATE TABLE grantlattice.proposal_versions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL, proposal_id uuid NOT NULL,
  version integer NOT NULL CHECK(version>0), revision integer NOT NULL CHECK(revision>0),
  sealed_snapshot text NOT NULL, content_hash text NOT NULL CHECK(content_hash ~ '^[0-9a-f]{64}$'),
  created_by uuid NOT NULL REFERENCES grantlattice.users(id), created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE(tenant_id,id), UNIQUE(tenant_id,proposal_id,version), UNIQUE(tenant_id,proposal_id,id),
  FOREIGN KEY(tenant_id,proposal_id) REFERENCES grantlattice.proposal_workspaces(tenant_id,id)
);

ALTER TABLE grantlattice.proposal_workspaces
  ADD CONSTRAINT proposal_current_version_same_workspace
  FOREIGN KEY(tenant_id,id,current_version_id) REFERENCES grantlattice.proposal_versions(tenant_id,proposal_id,id)
  DEFERRABLE INITIALLY DEFERRED;

CREATE TABLE grantlattice.proposal_decisions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), tenant_id uuid NOT NULL,
  proposal_id uuid NOT NULL, version_id uuid NOT NULL,
  actor_id uuid NOT NULL REFERENCES grantlattice.users(id),
  decision text NOT NULL CHECK(decision IN ('review_approved','changes_requested','authorized','reopened','submission_recorded')),
  sealed_notes text NOT NULL, created_at timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY(tenant_id,proposal_id,version_id) REFERENCES grantlattice.proposal_versions(tenant_id,proposal_id,id)
);

CREATE TABLE grantlattice.proposal_submissions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), tenant_id uuid NOT NULL,
  proposal_id uuid NOT NULL, version_id uuid NOT NULL,
  submitted_at timestamptz NOT NULL, recorded_by uuid NOT NULL REFERENCES grantlattice.users(id),
  sealed_receipt text NOT NULL, created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE(tenant_id,proposal_id),
  FOREIGN KEY(tenant_id,proposal_id,version_id) REFERENCES grantlattice.proposal_versions(tenant_id,proposal_id,id)
);

CREATE TABLE grantlattice.award_workspaces (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), tenant_id uuid NOT NULL, grant_id uuid NOT NULL,
  revision integer NOT NULL DEFAULT 1 CHECK(revision>0),
  status text NOT NULL CHECK(status IN ('Setup','Setup review','Setup reviewed','Active','Amendment setup','Closed')),
  sealed_payload text NOT NULL, created_by uuid NOT NULL REFERENCES grantlattice.users(id),
  updated_by uuid NOT NULL REFERENCES grantlattice.users(id),
  created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE(tenant_id,grant_id), UNIQUE(tenant_id,id),
  FOREIGN KEY(tenant_id,grant_id) REFERENCES grantlattice.grants(tenant_id,id)
);

CREATE TABLE grantlattice.award_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), tenant_id uuid NOT NULL, award_id uuid NOT NULL,
  revision integer NOT NULL CHECK(revision>0),
  action text NOT NULL, actor_id uuid NOT NULL REFERENCES grantlattice.users(id),
  occurred_at timestamptz NOT NULL DEFAULT now(), content_hash text NOT NULL CHECK(content_hash ~ '^[0-9a-f]{64}$'),
  sealed_snapshot text NOT NULL, UNIQUE(tenant_id,award_id,revision),
  FOREIGN KEY(tenant_id,award_id) REFERENCES grantlattice.award_workspaces(tenant_id,id)
);

CREATE TABLE grantlattice.consulting_cases (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), tenant_id uuid NOT NULL,
  enquiry_id uuid NOT NULL UNIQUE,
  consultant_id uuid NOT NULL REFERENCES grantlattice.users(id),
  customer_id uuid NOT NULL REFERENCES grantlattice.users(id),
  revision integer NOT NULL DEFAULT 1 CHECK(revision>0),
  status text NOT NULL CHECK(status IN ('New','Triaged','Qualified','Quote sent','Accepted','In delivery','Completion requested','Completed','Declined','Cancelled')),
  sealed_payload text NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE(tenant_id,id),
  FOREIGN KEY(tenant_id,enquiry_id,consultant_id,customer_id) REFERENCES grantlattice.enquiries(tenant_id,id,consultant_id,customer_id)
);

CREATE TABLE grantlattice.consulting_case_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), tenant_id uuid NOT NULL, case_id uuid NOT NULL,
  revision integer NOT NULL CHECK(revision>0),
  action text NOT NULL, actor_id uuid NOT NULL REFERENCES grantlattice.users(id),
  occurred_at timestamptz NOT NULL DEFAULT now(),
  content_hash text NOT NULL CHECK(content_hash ~ '^[0-9a-f]{64}$'),
  sealed_snapshot text NOT NULL, UNIQUE(tenant_id,case_id,revision),
  FOREIGN KEY(tenant_id,case_id) REFERENCES grantlattice.consulting_cases(tenant_id,id)
);

CREATE TABLE grantlattice.consulting_document_scopes (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), tenant_id uuid NOT NULL, case_id uuid NOT NULL,
  document_id uuid NOT NULL, version_id uuid NOT NULL,
  filename text NOT NULL, version integer NOT NULL CHECK(version>0),
  sha256 text NOT NULL CHECK(sha256 ~ '^[0-9a-f]{64}$'),
  granted_by uuid NOT NULL REFERENCES grantlattice.users(id), granted_at timestamptz NOT NULL DEFAULT now(),
  expires_at timestamptz NOT NULL, revoked_at timestamptz,
  FOREIGN KEY(tenant_id,case_id) REFERENCES grantlattice.consulting_cases(tenant_id,id),
  FOREIGN KEY(tenant_id,document_id,version_id,version,sha256) REFERENCES grantlattice.document_versions(tenant_id,document_id,id,version,sha256),
  CHECK(expires_at>granted_at), CHECK(revoked_at IS NULL OR revoked_at>=granted_at)
);

CREATE TABLE grantlattice.consulting_preferences (
  tenant_id uuid NOT NULL, user_id uuid NOT NULL,
  disabled boolean NOT NULL DEFAULT false, dismissed_json jsonb NOT NULL DEFAULT '[]'::jsonb,
  PRIMARY KEY(tenant_id,user_id),
  FOREIGN KEY(tenant_id,user_id) REFERENCES grantlattice.memberships(tenant_id,user_id),
  CHECK(jsonb_typeof(dismissed_json)='array')
);

CREATE TABLE grantlattice.outbox (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(), tenant_id uuid REFERENCES grantlattice.tenants(id),
  event_type text NOT NULL, aggregate_id uuid NOT NULL,
  schema_version integer NOT NULL CHECK(schema_version>0),
  payload jsonb NOT NULL, occurred_at timestamptz NOT NULL DEFAULT now(),
  published_at timestamptz
);

CREATE INDEX memberships_user_idx ON grantlattice.memberships(user_id,tenant_id);
CREATE INDEX grants_tenant_idx ON grantlattice.grants(tenant_id,stage);
CREATE INDEX audit_tenant_time_idx ON grantlattice.audit_events(tenant_id,occurred_at);
CREATE INDEX enquiries_consultant_idx ON grantlattice.enquiries(consultant_id,status);
CREATE INDEX document_tenant_idx ON grantlattice.documents(tenant_id,deleted_at);
CREATE INDEX facts_tenant_state_idx ON grantlattice.knowledge_facts(tenant_id,state);
CREATE INDEX alerts_unread_idx ON grantlattice.funding_alerts(tenant_id,created_at) WHERE read_at IS NULL;
CREATE INDEX proposal_decisions_idx ON grantlattice.proposal_decisions(tenant_id,proposal_id,created_at);
CREATE INDEX consulting_consultant_idx ON grantlattice.consulting_cases(consultant_id,updated_at);
CREATE INDEX consulting_tenant_idx ON grantlattice.consulting_cases(tenant_id,updated_at);
CREATE INDEX consulting_scopes_idx ON grantlattice.consulting_document_scopes(tenant_id,case_id);
CREATE INDEX outbox_pending_idx ON grantlattice.outbox(occurred_at) WHERE published_at IS NULL;

-- Deliberate deny by default. No Data API or client-role privileges; no policies
-- until the server-side authentication/authorization adapter is implemented and tested.
DO $$
DECLARE item record;
BEGIN
  FOR item IN SELECT tablename FROM pg_tables WHERE schemaname='grantlattice' LOOP
    EXECUTE format('ALTER TABLE grantlattice.%I ENABLE ROW LEVEL SECURITY', item.tablename);
    EXECUTE format('ALTER TABLE grantlattice.%I FORCE ROW LEVEL SECURITY', item.tablename);
  END LOOP;
END $$;
REVOKE ALL ON ALL TABLES IN SCHEMA grantlattice FROM PUBLIC, anon, authenticated, service_role;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA grantlattice FROM PUBLIC, anon, authenticated, service_role;
REVOKE ALL ON ALL FUNCTIONS IN SCHEMA grantlattice FROM PUBLIC, anon, authenticated, service_role;

COMMIT;
