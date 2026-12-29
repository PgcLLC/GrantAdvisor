# Multi-location funding portfolios — staging only

The **Multi-location funding** workspace combines up to 12 distinct US states, cities, and Census county FIPS per query, with OR matching. Up to 20 named portfolios can be saved by organization owners/managers; viewers/reviewers can read saved portfolios and the organization inbox. Portfolios can be enabled, paused, edited or removed (previous inbox alerts remain). Existing single-location views and watches are not changed.

- Reviewed local leads use the catalog's explicitly reviewed service-area aliases or statewide flags, not inferred eligibility. County searches match the named county (or a statewide service area), not every municipality in it. The local catalog is not a live grant feed.
- IRS research matches reported recipient city or state, or possible mailing county using the existing 2020 Census place reference. A filing/award row matching more than one selected scope is counted once. Historical giving is not an application opportunity. Positive minimum amount filters omit local leads without a published amount.
- Federal Grants.gov remains a separate search; there is no verified geographic eligibility filter for that source.
- In-app alerts use the existing tenant inbox and deduplication keys. A new scheduled database job checks due profiles daily at 13:25 UTC, including weekly profiles when due. The first check considers existing reviewed actionable local opportunities and historical filings imported since profile creation or material filter change. Existing daily deadline and federal source-change notices are preserved. No real-time, email or SMS delivery; local catalog changes require review.
- The new health marker exposes only a version and county-readiness flag. The UI is disabled until migration 20261229000100 is present. No production data or service-role secret is required.

## Staging rollout

1. Confirm the authorized Supabase staging project `eslnhqlukedkrxcajowo` and ensure migration 20261228000800 is installed and county reference is ready. Do not apply to production.
2. After repository CI checks pass (API, browser and ephemeral SQL), apply only `supabase/migrations/20261229000100_multi_location_funding.sql` using a project-scoped migration connection or authenticated SQL Editor. Preserve prior migration history; do not rerun previous migrations.
3. Execute `SELECT public.gl_multi_funding_status();` and verify the version and county readiness. Verify cron job `grantlattice-staging-multilocation-alerts` is active and scheduled at `25 13 * * *`. Verify the new private table has forced RLS and no client CRUD grants.
4. Deploy staging and verify `/api/v1/health` includes `multiFundingAccess: portfolios-v1` and `multiFundingCountyReady: true`. With a provisioned synthetic organization, add overlapping city/county plus another state, search both sources, save an enabled portfolio and confirm its first scheduled check. Verify independent tenant and read-only roles. Production must remain unchanged.

## Tests

`tests/multi-location.test.mjs` exercises API validation/role isolation. The browser check extends the existing geography cascade test with portfolio add/search/save/reopen. The county SQL smoke workflow compiles the new migration against synthetic PostgreSQL and verifies true union semantics, overlapping award counts, invalid county rejection, stale revisions, tenant isolation, daily/weekly cadence and replay-safe alerts. This is not a substitute for live staging database and cron verification.
