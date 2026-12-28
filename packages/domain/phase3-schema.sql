CREATE TABLE IF NOT EXISTS award_workspaces(
 id TEXT PRIMARY KEY,tenant_id TEXT NOT NULL,grant_id TEXT NOT NULL,revision INTEGER NOT NULL DEFAULT 1,
 status TEXT NOT NULL CHECK(status IN ('Setup','Setup review','Setup reviewed','Active','Amendment setup','Closed')),
 sealed_payload TEXT NOT NULL,created_by TEXT NOT NULL REFERENCES users(id),updated_by TEXT NOT NULL REFERENCES users(id),
 created_at TEXT NOT NULL,updated_at TEXT NOT NULL,
 UNIQUE(tenant_id,grant_id),UNIQUE(tenant_id,id),FOREIGN KEY(tenant_id,grant_id) REFERENCES grants(tenant_id,id)
);
CREATE TABLE IF NOT EXISTS award_events(
 id TEXT PRIMARY KEY,tenant_id TEXT NOT NULL,award_id TEXT NOT NULL,revision INTEGER NOT NULL,
 action TEXT NOT NULL,actor_id TEXT NOT NULL REFERENCES users(id),occurred_at TEXT NOT NULL,content_hash TEXT NOT NULL,sealed_snapshot TEXT NOT NULL,
 UNIQUE(tenant_id,award_id,revision),FOREIGN KEY(tenant_id,award_id) REFERENCES award_workspaces(tenant_id,id)
);
CREATE INDEX IF NOT EXISTS award_events_lookup ON award_events(tenant_id,award_id,revision);
