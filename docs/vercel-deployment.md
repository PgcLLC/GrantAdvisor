# Vercel frontend deployment

Import `PgcLLC/GrantAdvisor` with the project root set to the repository root (`.`). Choose **Other** for the framework preset. The committed `vercel.json` sets the build command to `npm run build:vercel` and the output directory to `dist`. Do not point the deployment at `apps/api` or use `npm start` as a build command. On an existing project, remove conflicting dashboard overrides and redeploy the newest commit.

The build copies only the eleven web assets. Vercel hosts the real frontend at `/`. A serverless status handler returns a structured HTTP 503 for `/api/v1/*`; the browser displays a clear unavailable workspace screen rather than demo sign-in buttons or a misleading successful connection. This is a hosted **frontend preview**, not a deployed SaaS backend. Local development remains unchanged (`npm start`, on loopback only).

Use staging branch previews to verify changes before enabling real organization accounts. The current SQLite application is intentionally local-only; do not put it in a Vercel function or copy the local database, encryption key or synthetic demo accounts to the cloud. A Supabase migration, secured identity, server-side PostgreSQL repository, scoped private document storage, and integration tests are prerequisites to enabling hosted workspace access. Never put privileged Supabase keys in frontend code.

Local verification: `npm run build:vercel`, `npm run check`, `npm test`. After Vercel deploys, verify the root URL and `/styles.css` return 200, and `/api/v1/health` returns the expected JSON 503. With an actual secured backend, health and routing must be replaced and verified alongside authorization before hosted sign-in is enabled.
