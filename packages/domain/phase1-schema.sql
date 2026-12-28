-- Local Phase 1 artifacts; production storage and malware scanning remain required.
CREATE TABLE IF NOT EXISTS documents (
  id TEXT PRIMARY KEY, tenant_id TEXT NOT NULL REFERENCES tenants(id), title TEXT NOT NULL,
  category TEXT NOT NULL, created_by TEXT NOT NULL REFERENCES users(id), created_at TEXT NOT NULL,
  deleted_at TEXT, UNIQUE(tenant_id,id)
);
CREATE TABLE IF NOT EXISTS document_versions (
  id TEXT PRIMARY KEY, tenant_id TEXT NOT NULL, document_id TEXT NOT NULL, version INTEGER NOT NULL,
  filename TEXT NOT NULL, mime TEXT NOT NULL, bytes INTEGER NOT NULL, sha256 TEXT NOT NULL,
  processing_status TEXT NOT NULL CHECK(processing_status IN ('text_validated','quarantined','deleted')),
  reason TEXT NOT NULL, ciphertext BLOB, iv BLOB, auth_tag BLOB, created_at TEXT NOT NULL,
  UNIQUE(tenant_id,id), UNIQUE(tenant_id,document_id,version),
  FOREIGN KEY(tenant_id,document_id) REFERENCES documents(tenant_id,id)
);
CREATE TABLE IF NOT EXISTS knowledge_facts (
  id TEXT PRIMARY KEY, tenant_id TEXT NOT NULL, document_version_id TEXT NOT NULL,
  field TEXT NOT NULL, value TEXT NOT NULL, source_line INTEGER NOT NULL, state TEXT NOT NULL
    CHECK(state IN ('proposed','verified','rejected','disputed','superseded','revoked')),
  created_by TEXT NOT NULL REFERENCES users(id), created_at TEXT NOT NULL,
  reviewed_by TEXT REFERENCES users(id), reviewed_at TEXT, review_reason TEXT,
  FOREIGN KEY(tenant_id,document_version_id) REFERENCES document_versions(tenant_id,id),
  UNIQUE(tenant_id,document_version_id,field,source_line)
);
CREATE INDEX IF NOT EXISTS documents_tenant ON documents(tenant_id,deleted_at);
CREATE INDEX IF NOT EXISTS facts_tenant ON knowledge_facts(tenant_id,state);
CREATE TABLE IF NOT EXISTS source_runs (
  id TEXT PRIMARY KEY, source TEXT NOT NULL, started_at TEXT NOT NULL, completed_at TEXT,
  outcome TEXT NOT NULL CHECK(outcome IN ('running','succeeded','partial','failed')),
  checked INTEGER NOT NULL DEFAULT 0, inserted INTEGER NOT NULL DEFAULT 0, error TEXT
);
CREATE TABLE IF NOT EXISTS opportunity_versions (
  id TEXT PRIMARY KEY, opportunity_id TEXT NOT NULL REFERENCES opportunities(id), version_hash TEXT NOT NULL,
  retrieved_at TEXT NOT NULL, source_url TEXT NOT NULL, snapshot_json TEXT NOT NULL,
  UNIQUE(opportunity_id,version_hash)
);
CREATE TABLE IF NOT EXISTS opportunity_watches (
  tenant_id TEXT NOT NULL REFERENCES tenants(id), opportunity_id TEXT NOT NULL REFERENCES opportunities(id),
  created_by TEXT NOT NULL REFERENCES users(id), created_at TEXT NOT NULL, PRIMARY KEY(tenant_id,opportunity_id)
);
CREATE TABLE IF NOT EXISTS funding_alerts (
  id TEXT PRIMARY KEY, tenant_id TEXT NOT NULL REFERENCES tenants(id), opportunity_id TEXT NOT NULL REFERENCES opportunities(id),
  kind TEXT NOT NULL, message TEXT NOT NULL, created_at TEXT NOT NULL, read_at TEXT,
  dedupe_key TEXT NOT NULL, UNIQUE(tenant_id,dedupe_key)
);
