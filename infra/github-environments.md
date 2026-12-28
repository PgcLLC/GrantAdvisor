# GrantLattice GitHub release environments

Repository: https://github.com/PgcLLC/GrantAdvisor (private). GrantLattice remains the application name.

## Repository configuration

| GitHub environment | Allowed branch | Purpose |
| --- | --- | --- |
| staging | staging | Internal verification and synthetic-data UAT |
| production | main | Approved, production-ready releases |

The two GitHub environment records and exact branch-name restrictions were created and verified in the repository settings on 2026-12-28. At that point the repository had no commits; the rules will match the named branches once created. Environment secrets and variables have not been added. No approval/reviewer protection was available in the current private repository environment settings. Do not confuse environment restrictions with branch protection or deployment infrastructure.

## Source control and promotion

1. Initial source-only import of the reviewed Phase 4 application on `main` and `staging`; neither branch deploys automatically yet.
2. Create feature branches and pull requests into `staging`. Require the GrantLattice checks workflow to pass and review the changes.
3. Manually validate a release candidate using the matching branch and target. This runs syntax checks and tests, packages the exact Git commit, and generates a checksum. It deliberately does not create a GitHub deployment record or publish the application.
4. After staging acceptance, open a pull request from `staging` to `main`. Review and merge. Restrict production deployments to the main branch and require a manual release approval once hosting and plan features support this.
5. Configure main and staging branch rulesets/required CI checks after initial push; prohibit force-push and direct unreviewed changes as supported by the repository plan.
6. Implement actual deployment jobs using the matching GitHub environment, separately scoped credentials and immutable staging-tested artifacts. No credential values belong in source or logs.

## Hosting is outstanding

This is a Node HTTP + SQLite local development prototype. The server intentionally refuses non-loopback binding and the data layer seeds demo accounts. GitHub environments are release-control metadata, not hosted servers. GitHub Pages cannot host this API. Do not bypass the loopback guard.

Before provisioning a live application, select a hosting provider and region, agree a spend limit, and implement secure production authentication, independent managed databases and storage, secrets/key management, audit/retention, backups and restore, HTTPS, monitoring, live source/AI configuration, test data isolation and an independently assessed production release checklist. Staging data must be synthetic; no production secrets or client records are copied to staging or Git.

## Initial push

The local workspace source directories are `apps`, `packages`, `infra`, `tests`, `scripts`, `docs`, `examples`, and `.github`, plus root source/configuration files. Ignore all data directories, database files, environment files (except blank/example configuration), keys, caches, logs and generated artifacts. The local source snapshot may be prepared in `github-import/` as a separate checkout due to workspace Git-metadata restrictions. Never use a force push. Confirm the remote is still empty before the initial push; if it has commits, fetch and review them first.

GitHub CLI connectivity was unavailable in the managed workspace. An authorized GitHub connection or an authenticated Git client outside that restricted execution environment is needed for publishing. No push or hosted deployment is claimed until independently verified.
