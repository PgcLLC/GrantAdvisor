# ADR 0001 — Local foundation and production boundaries

**Status:** accepted for the Phase 0 local prototype; production decisions pending.

The PRD proposes Next.js/React/TypeScript, a modular API, PostgreSQL, a worker/queue service and managed OIDC. On this machine registry access failed and PostgreSQL/Docker are unavailable. Use Node 22 built-in HTTP, ES modules, vanilla responsive HTML/CSS/JS, built-in experimental SQLite, and the Node test runner so the foundation runs without an install. No production deployment is supported. Keep domain code independent of HTTP/UI; migrate to TypeScript/Next.js/NestJS and PostgreSQL when dependencies are available. The Postgres DDL is a review draft, not a tested migration. Redis/queue, storage, AI, billing and identity providers are not configured.

**Tenant and identity:** synthetic accounts, scrypt password hashes, hash-only opaque sessions, HTTP-only SameSite Strict cookie, loopback-only binding, strict content type and same-origin guard. Production requires verified managed OIDC, MFA and secure TLS cookies, abuse monitoring, and policy tests on PostgreSQL. Tenant membership is checked for every scoped read/write; consultant and operations roles do not inherit customer rights.

**Provenance:** public opportunities in the current prototype are fictional, labeled synthetic. Do not claim live eligibility or compliance. Future source versions include source, retrieval timestamp and hash.

**Consultant delegated access:** customers share an individual grant summary and enquiry with Andrea through explicit consent. Sharing lasts up to 30 days, can be revoked immediately, and closes when engagement is declined/completed/cancelled. Andrea cannot browse tenant documents or other grants. Retained enquiry records are separate from revoked summary access. No automatic marketing, invoices, or contract acceptance.

**AI and billing:** all real providers remain disabled. No fake AI generated text, automatic submissions, compliance determinations or charges. Approvals and advanced transitions intentionally locked. Future work must use scoped retrieval, citation checks and human authorization; hosted billing/callback signature validation and idempotent ledger required.
