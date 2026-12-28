# Infrastructure baseline

Local-only Node HTTP server binds to loopback, with SQLite data excluded from source control. `migrations/001_foundation.postgres.sql` is the proposed initial PostgreSQL migration, not run in this environment. Validate database role separation, RLS, composite keys, transaction tenant context and negative tests against real PostgreSQL before staging. No cloud resources have been provisioned. Next steps: select cloud/region, configure managed identity and secret store, create separate staging database and private object storage, decide queue and worker runtime, and deploy after test and security review. The GitHub workflow is a CI template; it has not run remotely.

## Supabase deployment path

The Supabase-specific Phase 0-4 private-schema migration supersedes the two proposed DDL sketches for new Supabase projects. See [Supabase provisioning plan](../supabase/README.md). Apply to a confirmed isolated staging project first. The migration is deny-by-default, creates no customer or demonstration records, does not switch the existing SQLite runtime to PostgreSQL and must not be applied alongside the proposed migrations in this folder.
