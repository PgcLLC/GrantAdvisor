# Direct deployments from PgcLLC/GrantAdvisor

The existing Vercel project `grantadvisor` under `velopde` is disconnected from the inaccessible GitHub account. Do not reconnect the obsolete clone. GitHub Actions can deploy the trusted source without a Git provider connection, via Vercel's documented deployment API.

## Environments

- GitHub `staging` branch and environment → Vercel custom `staging` (not production).
- GitHub `main` branch and `production` environment → Vercel production, existing domain.
- Only the explicit 15-file hosted frontend manifest is sent to Vercel; no database, uploads, application encryption key, draft migrations or local settings.
- The browser-side demo stays local. Hosted workspace operations intentionally return HTTP 503 until real authentication and Supabase backend integration are completed.

## One-time GitHub setup

In **Settings → Environments**, use the existing branch-restricted environments. In each, create variables `VERCEL_TEAM_SLUG` (velopde) and `VERCEL_PROJECT_ID` (the existing Vercel project's ID). Create an environment secret `VERCEL_TOKEN` from a Vercel access token scoped to the intended team with a limited expiry. Enter it directly into GitHub; never commit it or paste it in chat. If you want CI to verify protected staging without manual browser access, add a dedicated optional `VERCEL_PREVIEW_BYPASS` environment secret for that project only. Do not disable deployment protection.

Run the **GrantLattice Vercel deployment** workflow for the `staging` branch in Actions. Review the deployment and smoke check outcome, then run it from `main` only after confirming the same reviewed release. Once both have passed and the branch protections are appropriate, optionally set repository variable `VERCEL_AUTO_DEPLOY` to `true` for push-triggered deployments. Manual dispatch is the default; no deployments are triggered on pull request code.

The workflow runs syntax checks, all regression tests, and the build, then obtains the project identity from Vercel and submits the small, allowlisted source files. It does not send the Vercel token to the website. It waits for READY and checks frontend, stylesheet and expected backend HTTP 503. Staging may require authenticated browser verification when deployment protection is enabled. Production is still a frontend preview until Supabase and identity are completed.
