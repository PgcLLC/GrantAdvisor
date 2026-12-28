CREATE TABLE IF NOT EXISTS consulting_cases(
 id TEXT PRIMARY KEY,tenant_id TEXT NOT NULL REFERENCES tenants(id),enquiry_id TEXT NOT NULL UNIQUE REFERENCES enquiries(id),
 consultant_id TEXT NOT NULL REFERENCES users(id),customer_id TEXT NOT NULL REFERENCES users(id),
 revision INTEGER NOT NULL DEFAULT 1,status TEXT NOT NULL CHECK(status IN ('New','Triaged','Qualified','Quote sent','Accepted','In delivery','Completion requested','Completed','Declined','Cancelled')),
 sealed_payload TEXT NOT NULL,created_at TEXT NOT NULL,updated_at TEXT NOT NULL,
 UNIQUE(tenant_id,id)
);
CREATE TABLE IF NOT EXISTS consulting_case_events(
 id TEXT PRIMARY KEY,tenant_id TEXT NOT NULL,case_id TEXT NOT NULL,revision INTEGER NOT NULL,
 action TEXT NOT NULL,actor_id TEXT NOT NULL REFERENCES users(id),occurred_at TEXT NOT NULL,content_hash TEXT NOT NULL,sealed_snapshot TEXT NOT NULL,
 UNIQUE(tenant_id,case_id,revision),FOREIGN KEY(tenant_id,case_id) REFERENCES consulting_cases(tenant_id,id)
);
CREATE TABLE IF NOT EXISTS consulting_document_scopes(
 id TEXT PRIMARY KEY,tenant_id TEXT NOT NULL,case_id TEXT NOT NULL,document_id TEXT NOT NULL,version_id TEXT NOT NULL,
 filename TEXT NOT NULL,version INTEGER NOT NULL,sha256 TEXT NOT NULL,granted_by TEXT NOT NULL REFERENCES users(id),
 granted_at TEXT NOT NULL,expires_at TEXT NOT NULL,revoked_at TEXT,
 FOREIGN KEY(tenant_id,case_id) REFERENCES consulting_cases(tenant_id,id)
);
CREATE TABLE IF NOT EXISTS consulting_preferences(
 tenant_id TEXT NOT NULL REFERENCES tenants(id),user_id TEXT NOT NULL REFERENCES users(id),disabled INTEGER NOT NULL DEFAULT 0,
 dismissed_json TEXT NOT NULL DEFAULT '[]',PRIMARY KEY(tenant_id,user_id)
);
CREATE INDEX IF NOT EXISTS consulting_cases_consultant ON consulting_cases(consultant_id,updated_at);
CREATE INDEX IF NOT EXISTS consulting_cases_tenant ON consulting_cases(tenant_id,updated_at);
CREATE INDEX IF NOT EXISTS consulting_scopes_case ON consulting_document_scopes(tenant_id,case_id);
