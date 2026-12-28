# Supabase provisioning plan - GrantLattice

Project supplied by project owner: eslnhqlukedkrxcajowo. Its role (staging or production) must be confirmed before any database mutation. Never share a project between staging and production.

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
2. Review `supabase/migrations/20261228000100_grantlattice_private_foundation.sql` and apply **only** after confirming there is no existing GrantLattice schema or conflicting application data. It creates 27 tables inside a new private schema using a single transaction. No demo data is inserted.
3. Run `supabase/verify/staging_schema.sql`. Verify 27 tables with RLS enabled/forced, no client role privileges, no runtime policies and zero seeded records. Run Supabase security advisors and review migration status.
4. The two earlier proposed PostgreSQL DDL files under infra/migrations are design references only; do not apply them together with this superseding private schema.
5. Port the application to asynchronous PostgreSQL transactions, Supabase Auth server-side JWT verification, per-request tenant membership checks, dedicated least-privileged runtime identities and narrowly scoped RLS policies. Validate negative tenant/role tests and exact-version consultant access. Use independent key management, private storage and scanner/quarantine processing; do not expose the private schema or browser-accessible service role credentials.
6. Create separate production project, apply the tested migration and runtime policy changes through approved promotion. Configure independent environments and backups, secret references, monitoring and restore tests. Do not copy demo data to production.

## Scope and current limitations

The private schema covers the Phase 0-4 persistence model and preserves opaque encrypted proposal/award/consulting payloads, immutable version identifiers and composite tenant foreign keys. Budget, deliverable and invoice records remain inside sealed case/workspace payloads, as in Phase 4. This is deliberately inaccessible to normal client roles until the runtime adapter and policies are implemented. The schema uses UUIDs and PostgreSQL date/time/JSON types, so the existing local SQLite adapter does not automatically switch to Supabase. The local demo remains intact. SQL verification against the actual PostgreSQL instance is pending connection and environment selection. No cloud infrastructure, keys or buckets are created by these files.
