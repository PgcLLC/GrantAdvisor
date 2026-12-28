# GrantLattice - Phase 4 Andrea consulting portal (local development)

Phase 4 extends the persistent application without replacing prior grants, documents, proposals or awards. Consulting is opt-in. The independently scoped portal is for Andrea, not a platform-wide administrator. The entire application remains a local synthetic/de-identified data prototype.

## Try the consulting lifecycle

1. Sign in as Northstar or Horizon owner and open **Expert services**. Browse the service catalogue or contextual support recommendations (dismiss/disable anytime). Select a service, write the request, choose only the grant summary and individual validated document versions you wish to share, set the duration and confirm consent.
2. Switch to **Andrea's consulting portal**. Review the pipeline, consenting clients and follow-ups. Open an enquiry; triage and qualify it, add private notes, and view only explicitly shared active source versions. Messages are in-app only.
3. Issue a manual quote with scope, fee, currency, expiry, due date, deliverables and terms. Switch to the customer owner to accept the exact version or decline and request changes. Andrea cannot accept on the customer's behalf.
4. Andrea starts the engagement and assigns tasks. Each party can update its own assignment. Submit text deliverables; the customer reviews the exact version and can request changes, then approve a revised version.
5. Record external invoices and partial or full receipts in the agreed currency. Totals cannot exceed the accepted quote; duplicate references and overpayments are refused. These records are not statutory tax invoices or payment requests.
6. When every task is done and the latest deliverables accepted, Andrea requests completion, then the owner confirms and leaves feedback. Source authorization ends. Quote, deliverable, invoice and scoped case exports remain available; customer records never include Andrea's private notes. Earlier consented enquiries may be explicitly imported, without creating commercial acceptance.

## Separate fictional prepopulated walkthrough

```powershell
node --experimental-sqlite scripts/create-phase4-demo.mjs
$env:GRANTLATTICE_DB='data/phase4-demo.sqlite'
$env:PORT='4175'
npm start
```

Open http://127.0.0.1:4175 and choose Andrea's consulting portal. There is a fictional Northstar active engagement with a pending delivery review, invoice and partial receipt, another enquiry, and a fictional Horizon quote awaiting decision. Switch to the selected customer persona to respond. The main workspace remains on port 4173. The demo creator refuses to overwrite any existing demo DB or key.

See [ADR-0005](docs/adr/0005-phase4.md) for architecture, security boundary and deferred work. Run `npm run check` and `npm test`. Optional browser journey: `node --experimental-sqlite scripts/phase4-browser-check.mjs` with Playwright and browser installed; set GRANTLATTICE_PLAYWRIGHT_MODULE and GRANTLATTICE_CHROME_PATH if necessary. The tests use isolated in-memory stores.

---
# GrantLattice - Phase 3 Award Management, Compliance and Reporting (local development)

Phase 3 extends the existing persistent local application. Grants, verified evidence, proposals and Andrea consulting enquiries are preserved. This is a fictional/de-identified-data prototype, not a production accounting or compliance certification system.

## Try Phase 3

For an existing submitted grant, open Awards and select Record award. Explicitly confirm receipt of an award notice (fictional sample for demo data). Upload a validated TXT document categorized **Award agreement**, for example `examples/award-agreement.txt`. Then:

1. Load the agreement; verify extracted amount, currency, reference, period and restrictions; review each source clause; add missed lines as needed.
2. Map required clauses to dated obligations with an assigned owner and evidence expectations. Create grant-funded category allocations totaling the award amount under Finance.
3. Request independent setup review. Sign into the same tenant's independent reviewer account, review and accept or reject the exact setup. Switch back to the owner to activate.
4. Submit obligation evidence, record actual manual expenses (use validated Financial evidence), add governance controls and impact indicators, then have an independent reviewer accept or reject each record. The demo examples include fictional receipt and delivery files.
5. In Reports freeze the reporting period or final report; inspect the fingerprint and missing-data flags; switch to the independent reviewer to review. Download the approved report as Markdown, reviewed expense CSV or JSON. Record closeout and remaining funds disposition only after all configured checks and current final report review. History exports an audit JSON with proposal snapshot, award revision hashes and document version metadata.
6. For revised terms, start Amendment, load a different current agreement, verify terms and remap obligations, reallocate baseline, and repeat setup review/activation. No financial or compliance status is automatically certified.

## Separate prepopulated fictional walkthrough

To avoid changing your workspace records, a separate sample database can be created once:

```powershell
node --experimental-sqlite scripts/create-phase3-demo.mjs
$env:GRANTLATTICE_DB='data/phase3-demo.sqlite'
$env:PORT='4174'
npm start
```

Open http://127.0.0.1:4174, choose Northstar owner, then Awards → Community Resilience Initiative. The walkthrough has a fictional active award, reviewed delivery evidence, an approved expense, a pending expense, unresolved control/indicator and a frozen interim report. The original workspace remains on port 4173. The seed script refuses to overwrite an existing demo DB or key. All example accounts are synthetic. Never submit examples to a real funder.

See [ADR-0004](docs/adr/0004-phase3.md) for architecture rationale and deferred PRD items. Automated tests use in-memory data: run `npm run check` and `npm test`. Optional full browser test: with Playwright available, run `node --experimental-sqlite scripts/phase3-browser-check.mjs` (set GRANTLATTICE_PLAYWRIGHT_MODULE and GRANTLATTICE_CHROME_PATH if needed). It performs award setup, review, delivery, finance, controls, reports, closeout and audit export without modifying user records.

## Phase 2 Proposal Studio (local development)

Phase 2 extends the persistent Phase 0 and 1 application, migrating the existing database without replacing its tenant, evidence, opportunities or consulting records. Use synthetic or de-identified data only.

## Phase 2: explore the complete proposal flow

1. Sign in as **Northstar owner**. In Evidence library upload the example organization profile and verify at least one proposed fact in Knowledge base. Upload the fictional `examples/funder-guidance.txt` categorized **Funder guidance**. This category is not treated as organization knowledge.
2. In **Proposal Studio**, select a saved opportunity and create its proposal. Open Requirements, extract the guidance, review each candidate, add omitted source lines if needed, verify its mandatory status, mapped section and coverage rationale, and confirm the complete guidance review. If a source document changes, extract its new version.
3. In Draft, choose verified source facts, generate a local evidence draft, apply the suggestion, fill missing details, review the evidence and save each section. External AI remains disabled by default. Any edits after review require a new human review; changes to mapped content reset requirement coverage.
4. Add Budget items with whole quantity, decimal unit price and grant/cost-share source. Confirm the budget, complete the budget narrative and recheck mapped requirements. Budget changes invalidate review checks.
5. In **Review & export** resolve readiness blockers and freeze an exact version. Switch to **Northstar independent reviewer**, reopen the grant, preview the frozen version, review narrative/evidence, requirements and budget, and approve or request changes. Switch back to the owner to authorize the exact reviewed version.
6. Preview and download the frozen proposal (Markdown), budget (CSV) and snapshot (JSON). The app labels drafts/historical exports as not valid for submission. Submit independently through the funder website and then record the timestamp and external receipt in GrantLattice. Never submit demo data.

New demo reviewer accounts: `northreview@demo.grantlattice.test` and `horizonreview@demo.grantlattice.test`; same documented demo password. The legacy read-only viewer cannot access private proposals. Andrea's consultant still sees only explicitly shared grant summaries.

### Optional external AI

The local composer is deterministic and not an LLM. To enable the optional adapter, configure the process environment before starting:

```powershell
$env:GRANTLATTICE_ENABLE_AI='true'
$env:GRANTLATTICE_AI_MODEL='<your approved model ID>'
# Set OPENAI_API_KEY securely in the process environment, never commit or paste it into app content.
npm start
```

The adapter is opt-in and requires explicit consent for each generation; it sends selected verified fact values, section title and confirmed mapped guidance clauses to the configured provider. It requests structured evidence/plan/missing-input paragraphs and checks aliases and novel numbers. These checks do not prove factual accuracy, and there has been no live external model call. The request sets `store:false`; this is not a contractual zero-retention guarantee. Review data-processing terms before using anything sensitive. No key is included and the local network did not allow external grant API requests in Phase 1. PDF/DOCX remain encrypted and quarantined.

See [ADR-0003](docs/adr/0003-phase2.md) for controls and production/deferred PRD items. Run `npm run check` and `npm test` for automated regression tests. Optional browser smoke test: with Playwright available, run `node --experimental-sqlite scripts/phase2-browser-check.mjs`. Set GRANTLATTICE_PLAYWRIGHT_MODULE to a Playwright module path and GRANTLATTICE_CHROME_PATH to a Chrome executable if needed. It uses only a temporary in-memory database.

## Phase 1 funding intelligence (local development)

Phase 1 extends the existing Phase 0 application. The local database is migrated without replacing prior tenant, grant or consulting records. Use fictional or de-identified information only; this environment has demonstration credentials, a local SQLite database and a file-based encryption key, not production identity/storage infrastructure.

## Phase 1 workflows

1. Open **Evidence library** and upload `examples/organization-profile.txt` or another safe UTF-8 text file (maximum 256 KB). PDF/DOCX candidates up to 2 MB are encrypted and quarantined; no extraction, preview, or download is enabled until malware scanning and isolated parsers are configured. Behind the scenes the app validates filenames, encoding, size, signatures, encrypts content and extracted fact values with AES-256-GCM, and retains hash/version metadata. It does not claim malware scanning. The encryption key is in `data/grantlattice.sqlite.key`; the local file and database are excluded from source archives. Keep both to use the same database; production requires managed keys and encrypted infrastructure.
2. Open **Knowledge base**. Each proposed fact is linked to a file version and line. Verify, reject, or resolve a conflicting singleton fact with a reason. Only current verified evidence is used for matching. New versions supersede previous facts and deletion removes encrypted payloads from active records and revokes their facts; metadata/audit remains, and database free pages/backups are not guaranteed erased.
3. Open **Funding Radar**. The Examples view contains explicitly fictional records. The Official source view contains only connector-ingested Grants.gov records. Select **Refresh Grants.gov** and optionally enter a public keyword—do not include confidential organization context. Search and detail use official no-key endpoints ([API guide](https://grants.gov/api/api-guide), [search2](https://grants.gov/api/common/search2), [fetchOpportunity](https://grants.gov/api/common/fetchopportunity)) with a bounded batch of up to 12 search results and 8 detail requests; search-only records show missing details. Refresh failures preserve last successful records and surface the failure. The local network rejected a real Grants.gov request (`EACCES`); actual live results have not been fetched in this environment. Connector success, changes, replay and failure were tested using isolated fictional response fixtures, never loaded into the persistent demo DB.
4. Inspect match details. The index is a deterministic term/synonym overlap heuristic with applicant-category signals, source caveats, and links to verified evidence. It is not an LLM, a validated award probability, or a definitive eligibility decision. Geographic restrictions and detailed applicant qualifications require human verification. Reviewer/owner permissions are required to confirm facts; viewers receive profile-only matching and no evidence access.
5. Watch or save grants; funding alerts show source changes discovered during refresh and approaching deadlines during workspace use. Refresh only checks returned records; it is not comprehensive watchlist polling. Email, continuous polling, background jobs, and external AI remain pending.

### Verification

Run `npm run check` and `npm test`. Phase 0 and Phase 1's automated tests cover session/tenant isolation, encrypted document values, quarantine, rejection of invalid file types, duplicate prevention, versioning, conflict resolution, scoped evidence access, source parsing, version deduplication, preserved data on failure, watch/deadline alerts and HTTP guards. Browser verification used isolated in-memory test data for the complete evidence → knowledge → matching → watch flow, then confirmed another tenant could not see the account's files. See [ADR-0002](docs/adr/0002-phase1.md).

A runnable local prototype implementing the customer workspace, the independent Andrea consulting workspace, an operations metadata console, and a scoped API/data model. The [PRD](GrantLattice-PRD.md) is the product specification. It is not a production SaaS. Seeded organizations, grants, accounts and metrics are synthetic examples. Official grants can be retrieved only after a successful connector refresh; no provider keys, subscriptions or external AI runs are present.

## Run locally

Requires Node.js 22.11 or newer with built-in experimental SQLite. No dependency install or internet required.

```powershell
npm start
```

Open http://127.0.0.1:4173. Demo workspace buttons create real local sessions. If signing in manually, addresses are `northstar@demo.grantlattice.test`, `horizon@demo.grantlattice.test`, `reviewer@demo.grantlattice.test`, `andrea@demo.grantlattice.test`, and `ops@demo.grantlattice.test`; all use `GrantLattice-demo-2026!`. Never reuse these accounts or credentials in production. `data/grantlattice.sqlite` persists local changes. To use a different local DB set `$env:GRANTLATTICE_DB='data/another.sqlite'` before startup. The server refuses external bindings and `DEMO_MODE=false`.

```powershell
npm run check
npm test
```

## Explore

1. Sign into Northstar, browse Funding Radar, save an opportunity, and move it through early-stage pipeline states. View activity in Settings, or update organization profile.
2. Sign out and switch to Horizon. It has a different profile and grants, without access to Northstar. Read-only reviewer cannot save or change grants/profile.
3. In Northstar's Expert services, request optional consultation; select a grant summary and explicitly consent. Sign into Andrea's portal, view the enquiry and authorized summary, and change the enquiry status. Switch back to revoke access, then confirm it no longer opens for Andrea.
4. Switch to Operations; only aggregate metadata and disabled-provider status are shown.
5. Awards, Compliance, Reports, Evidence library and Proposal Studio are available with local controls described above. No automatic submissions are possible.

## Structure

```
apps/web/             Responsive web foundation (HTML/CSS/JS)
apps/api/             HTTP API, session and route guards
apps/worker/          Planned durable worker boundary
packages/domain/      SQLite schema, data store, domain policy
infra/migrations/     Proposed production PostgreSQL migration
docs/adr/             Architecture decisions and limitations
tests/                Domain and HTTP security regression tests
scripts/              Syntax verification
.github/workflows/    CI template
```

## Phase 0 acceptance status

| Deliverable | Status |
|---|---|
| Modular project structure and local runtime | Implemented |
| Responsive design system/customer/consultant/operator layouts | Implemented |
| Two isolated tenant accounts and independent reviewer roles | Implemented locally; regression tests |
| Session authentication and logout | Implemented locally; not production OIDC |
| Persistent organization and opportunity/grant records | Implemented with SQLite and fictional data |
| Scoped consultation consent, access and revocation | Implemented for grant summary only |
| Audit events and metadata-only operations | Implemented locally |
| PostgreSQL schema / CI | Draft migration and workflow; not executed remotely |
| Production staging deploy, cloud resources and managed identity | Pending region/vendor/budget, dependency installation and security validation |
| Live source API feasibility | Pending supported network/key access; no live source connected |
| Next.js, TypeScript, NestJS, managed queue and object store | Pending; no packages installed because registry unavailable |

## Next engineering increment

Next implement the expanded Andrea consulting engagement portal and scoped delivery workflow. Confirm the first customer geography and source rights, and validate external integrations. Replace demo identity/SQLite before deployment; test PostgreSQL RLS and scoped access including consultation projection, add storage quarantine, create staging IaC and validate all PRD P0 launch gates. Appendix architecture decisions are in `docs/adr/0001-foundation.md`.
