# Supabase provisioning plan — GrantLattice

Project supplied by project owner: eslnhqlukedkrxcajowo, designated staging. Never share a project between staging and production. The private foundation migration was applied and verified through the Supabase Dashboard after confirming the project was empty. See `docs/staging-identity.md` for the staged identity rollout and manual migration-history reconciliation.

## Connection

The exact supplied project-scoped MCP URL and authentication commands are:

```powershell
codex mcp add supabase --url "https://mcp.supabase.com/mcp?project_ref=eslnhqlukedkrxcajowo&features=docs%2Caccount%2Cdatabase%2Cdebugging%2Cdevelopment%2Cfunctions%2Cbranching%2Cfeedback%2Cnotebooks"
codex mcp login supabase
codex mcp list
```

Use the OAuth browser flow and /mcp in the interactive Codex session to verify the server. No credentials or access tokens belong in the project or GitHub. The managed Windows workspace did not have a callable Codex CLI; the first configuration command could not be run there. Alternatively connect Supabase directly in ChatGPT, then verify the exact project with its management API.

## Provisioning gates

1. Confirm that the specified project is staging and inspect its migrations, database tables, schemas and access configuration. If the project is production, prepare a separate staging project first, with authorization for any incurred costs.
2. The initial migration `supabase/migrations/20261228000100_grantlattice_private_foundation.sql` has been applied to this staging project following an empty-database preflight. It creates 27 private tables inside one transaction. No demo data was inserted. Do not re-run it against the existing staging schema.
3. Initial verification confirmed 27 tables with RLS enabled/forced, zero client table/schema privileges and policies, and zero users, tenants, documents and consulting cases. After the identity migration, authenticated gets specific function execution and schema usage only; table CRUD remains denied. Run the identity verifiers and Supabase security advisors, and reconcile the migration history before enabling automated deployment.
4. The two earlier proposed PostgreSQL DDL files under infra/migrations are design references only; do not apply them together with this superseding private schema.
5. The staging identity pilot uses Supabase Auth server-side token validation and a narrow read-only membership context. Port the remaining application to asynchronous PostgreSQL transactions, per-request tenant membership checks, dedicated least-privileged runtime identities and narrowly scoped RLS policies. Validate negative tenant/role tests and exact-version consultant access. Use independent key management, private storage and scanner/quarantine processing; do not expose the private schema or browser-accessible service role credentials.
6. Create separate production project, apply the tested migration and runtime policy changes through approved promotion. Configure independent environments and backups, secret references, monitoring and restore tests. Do not copy demo data to production.

## Scope and current limitations

The private schema covers the Phase 0-4 persistence model and preserves opaque encrypted proposal/award/consulting payloads, immutable version identifiers and composite tenant foreign keys. Budget, deliverable and invoice records remain inside sealed case/workspace payloads, as in Phase 4. No table CRUD access is granted to normal client roles. The schema uses UUIDs and PostgreSQL date/time/JSON types, so the existing local SQLite adapter does not automatically switch to Supabase. The local demo remains intact. No storage buckets or secret keys are created by these files.
