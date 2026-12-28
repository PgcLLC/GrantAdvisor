CREATE TABLE IF NOT EXISTS proposal_workspaces (
  id TEXT PRIMARY KEY,tenant_id TEXT NOT NULL,grant_id TEXT NOT NULL,revision INTEGER NOT NULL DEFAULT 1,
  workflow TEXT NOT NULL CHECK(workflow IN ('Draft','In review','Changes requested','Reviewed','Authorized','Submitted')),
  sealed_payload TEXT NOT NULL,created_by TEXT NOT NULL REFERENCES users(id),updated_by TEXT NOT NULL REFERENCES users(id),
  created_at TEXT NOT NULL,updated_at TEXT NOT NULL,current_version_id TEXT,
  UNIQUE(tenant_id,grant_id),UNIQUE(tenant_id,id),FOREIGN KEY(tenant_id,grant_id) REFERENCES grants(tenant_id,id)
);
CREATE TABLE IF NOT EXISTS proposal_versions (
  id TEXT PRIMARY KEY,tenant_id TEXT NOT NULL,proposal_id TEXT NOT NULL,version INTEGER NOT NULL,
  revision INTEGER NOT NULL,sealed_snapshot TEXT NOT NULL,content_hash TEXT NOT NULL,created_by TEXT NOT NULL REFERENCES users(id),created_at TEXT NOT NULL,
  UNIQUE(tenant_id,id),UNIQUE(tenant_id,proposal_id,version),FOREIGN KEY(tenant_id,proposal_id) REFERENCES proposal_workspaces(tenant_id,id)
);
CREATE TABLE IF NOT EXISTS proposal_decisions (
  id TEXT PRIMARY KEY,tenant_id TEXT NOT NULL,proposal_id TEXT NOT NULL,version_id TEXT NOT NULL,actor_id TEXT NOT NULL REFERENCES users(id),
  decision TEXT NOT NULL CHECK(decision IN ('review_approved','changes_requested','authorized','reopened','submission_recorded')),sealed_notes TEXT NOT NULL,created_at TEXT NOT NULL,
  FOREIGN KEY(tenant_id,proposal_id) REFERENCES proposal_workspaces(tenant_id,id),FOREIGN KEY(tenant_id,version_id) REFERENCES proposal_versions(tenant_id,id)
);
CREATE TABLE IF NOT EXISTS proposal_submissions (
  id TEXT PRIMARY KEY,tenant_id TEXT NOT NULL,proposal_id TEXT NOT NULL,version_id TEXT NOT NULL,submitted_at TEXT NOT NULL,recorded_by TEXT NOT NULL REFERENCES users(id),sealed_receipt TEXT NOT NULL,created_at TEXT NOT NULL,
  UNIQUE(tenant_id,proposal_id),FOREIGN KEY(tenant_id,proposal_id) REFERENCES proposal_workspaces(tenant_id,id),FOREIGN KEY(tenant_id,version_id) REFERENCES proposal_versions(tenant_id,id)
);
CREATE INDEX IF NOT EXISTS proposal_version_lookup ON proposal_versions(tenant_id,proposal_id,version);
CREATE INDEX IF NOT EXISTS proposal_decision_lookup ON proposal_decisions(tenant_id,proposal_id,created_at);
