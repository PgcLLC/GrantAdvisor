# Historical county research — staging only

The 2020 Census national county and place-by-county reference lists are pinned to a documented vintage. The first reference contains counties and county equivalents; the second includes incorporated places and census-designated places, including one relationship per county for multi-county places. The county loader validates both official headers, state coverage, row counts, FIPS relationships and source SHA-256. It uses only the existing restricted IRS ingestion HMAC and publishable key, with no service role. The immutable reference becomes visible after completion, not during partial loading.

County matching is conservative: a reported IRS recipient city must exactly match a normalized Census place name within the same state. No fuzzy guesses, street addresses or ZIPs are used. A multi-county place is a candidate for every listed county, and each award is counted once per selected county; do not sum such searches nationwide. Non-Census mailing names and spelling/alias differences may not match. The directory is the 2020 vintage, not a promise of current boundaries (notably Connecticut's later planning-region changes). A match is a possible recipient mailing geography, not the funded population or a grant eligibility restriction. City/state search remains available independently.

## Activation steps

1. Apply `supabase/migrations/20261228000800_irs_county_matching.sql` to authorized staging project eslnhqlukedkrxcajowo, not production. The migration creates private tables, narrow HMAC loader, authenticated reference/list/search RPCs and public non-sensitive readiness.
2. From the staging-only worker environment run `python3 -m scripts.irs_counties` using existing `GL_IRS_INGEST_KEY` and `GL_IRS_PUBLISHABLE_KEY`. `--verify-only` validates the official source without touching the database.
3. Verify readiness via `SELECT public.gl_irs_county_status();` and run `supabase/verify/staging_irs_county_isolation.sql` (rollback-only). Run `supabase/verify/staging_irs_isolation.sql` to verify the existing alerts, or run the live scheduler once via `SELECT grantlattice.irs_generate_alerts();` if explicitly authorized. The latter generates real in-app alerts and updates last-run status.
4. In the signed-in staging app, Funder intelligence -> select state -> county; search and verify ambiguous matches are labeled. The county field is gated by database status. Funding alerts still use city/state/topic, not county watches.

No production database or application changes; the new reference is a staging feature. 
