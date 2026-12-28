# GrantLattice — Product Requirements Document

**Version:** 1.0 (proposed baseline)  
**Date:** 28 December 2026  
**Client:** Andrea  
**Product:** GrantLattice (working name; brand clearance pending)  
**Status:** Ready for discovery validation and initial engineering backlog; not approved for production launch  
**Audience:** Andrea, product owner, design, engineering, security, and pilot customers

## 1. Executive decision

GrantLattice will be a self-service, multi-tenant SaaS platform for organizations seeking and administering grant funding. It will connect funding discovery, qualification, evidence-based proposal preparation, approvals, award activation, financial oversight, compliance, reporting and renewal in one workspace. Andrea will operate an optional, integrated consulting practice through a separate consultant portal. Customers can use all purchased self-service functionality without hiring Andrea; professional assistance is offered only where helpful and voluntarily requested.

The product's distinctive organizing principle is a traceable relationship between a grant requirement, its authoritative source, a responsible owner, the work performed, the evidence produced and the approval decision. This relationship persists when an opportunity becomes an application and, if funded, an award. AI proposes and drafts; deterministic services enforce permissions and workflow gates; authorized humans decide, submit, approve and authorize expenditure. The product supports compliance work but does not certify legal or regulatory compliance.

**Recommendation:** Build a narrow but complete self-service lifecycle first, including an evidence library, proposal editor, requirements register, basic budget and award management, and consulting intake. Expand geography, enterprise workflows and accounting integrations after pilot validation. Use a modular monolith with asynchronous document and AI workers rather than premature microservices.

### 1.1 Outcomes and non-goals

- Customer outcome: find relevant funding, decide whether to pursue it, produce a reviewable application with reliable sources, then track award conditions without re-entering the same information.
- Andrea outcome: convert voluntary service enquiries into consulting engagements, deliver services inside authorized client workspaces and track consulting performance separately from SaaS subscriptions.
- Platform outcome: sustainable subscriptions, transparent AI usage, high customer trust and a growing reusable grant knowledge base.
- Non-goals at launch: grantmaker application intake and award selection, open consultant marketplace, payment disbursement or accounting system of record, automatic grant application submission, regulated legal opinions, guaranteed award success, broad global source coverage, or autonomous changes to authoritative documents.

## 2. Product strategy and market

### 2.1 Primary users and initial market

The working go-to-market hypothesis is English-speaking nonprofits, small organizations and independent grant professionals pursuing US grants, with Andrea initially the sole consulting provider. This is an assumption, not a requirement confirmed by Andrea. Validate geography, currency, language, grant sectors and Andrea's service capacity before implementing jurisdiction-specific rules or entering paid production. Other markets (research institutions, SMEs, agencies, international development organizations) should be supported by the data model, not by an initial promise of comprehensive data coverage.

| Persona | Job to be done | Success condition |
|---|---|---|
| Executive / owner | Choose a funding strategy and authorize applications | Clear pipeline, readiness, exposure and approvals |
| Grant writer | Research and write multiple applications efficiently | Relevant sources and reusable verified facts without duplicate entry |
| Program manager | Plan, deliver and evidence grant outcomes | Assigned milestones and progress data |
| Finance manager | Review budgets, expenditure and reporting | Reconciled financial inputs and documented approvals |
| Governance reviewer | Evaluate risks and required controls | Source-linked obligations and review history |
| External consultant (Andrea) | Deliver contracted services efficiently | Qualified enquiries, scoped document access, deliverables and invoicing |
| Platform operations | Run ingestion, billing and support safely | Reliable services, tenant isolation and incident observability |

### 2.2 Competitive design inputs

Public product descriptions informed the following design choices; these are not hands-on assessments or claims that other platforms cannot provide the proposed combination.

| Reference | Capability worth learning from | GrantLattice implementation emphasis |
|---|---|---|
| [Instrumentl](https://www.instrumentl.com/product-overview) | Discovery, application assistance, award and spend tracking | Source freshness, one continuous grant record, approved budget baseline |
| [Grantable](https://grantable.co/docs/features/grants) | Unified pipeline and AI-supported grant work | Role-specific workflows and explicit evidence/approval transitions |
| [Grant Assistant](https://www.grantassistant.ai/respond) | Requirement matrix and proposal review | Every mandatory requirement mapped to a response or evidence |
| [FundRobin](https://fundrobin.com/organisation-brain) | Reviewed reusable organizational knowledge | Fact versioning, conflict resolution, expiry and source citations |
| [Grantwell](https://www.grantwell.co/) | Award obligations, financial tracking and auditability | Requirement-to-obligation continuity and amendment impact review |
| [Euna Grants](https://eunasolutions.com/solutions/grants/seeker/) | Configurable workflows, team coordination and compliance | Lightweight default workflow with configurable policy gates |
| [GrantRelay](https://grantrelay.com/) | Proposed reviewer-oriented coaching and drafting tools | Distinguish coaching from actual funder scoring; support export and review |

### 2.3 Metrics and pilot hypotheses

Targets below are proposed pilot objectives, not demonstrated results. Establish baselines with design partners before locking commitments.

| Metric | Definition | Initial target |
|---|---|---|
| Activation | New workspaces with profile, one verified fact and saved grant within 7 days / new workspaces | ≥60% |
| Time to first shortlist | Median active time from profile completion to first 3 saved relevant grants | ≤20 minutes |
| Application preparation time | Median active time from pursuit to review-ready draft vs measured baseline for comparable applications | 30% reduction |
| Requirement mapping completeness | Confirmed mandatory requirements with response/evidence, disposition or owner / all confirmed mandatory requirements | 100% before submission authorization |
| Citation integrity | Sampled factual draft claims traceable to an accessible supporting source / sampled factual claims | ≥98%; unsupported claims labeled, never silently passed |
| Obligation readiness | Active awards with reviewed obligation plan, owners and due dates / active awards | ≥95% within agreed onboarding period |
| Consulting conversion | Paying customer workspaces that initiate an explicit service enquiry in a month / active paying customer workspaces | Measure baseline; no artificial conversion gate |
| Engagement conversion | Accepted engagements / qualified consulting enquiries | Measure baseline by service; review capacity |
| Retention | Paid organizations still subscribed after 90 days / paid organizations in cohort | ≥80% pilot hypothesis |
| Trust | Cross-tenant read/write or unauthorized consultant access incidents | 0 tolerated; launch blocker |

Measure by workspace and cohort, exclude seeded demos and internal users, define event timestamps and deduplicate. Award rate is a descriptive lagging outcome, never a promise or unvalidated prediction. Track cost per activated tenant, AI cost per completed task, support tickets, failed imports, source freshness, and consulting contribution margin separately.

## 3. Product boundaries and release scope

**P0 — MVP:** responsive web app, self-service onboarding, verified knowledge library, one live grant source plus manual grants, discovery and eligibility, pipeline, source-linked proposal writing and review, simple budgets, human submission recording, award upload/requirements extraction, obligations and evidence, basic manual spend/impact records, reports and export, consulting enquiry and engagement workspace, core SaaS billing, access control, audit events and operations console.

**P1 — Growth:** additional permitted data sources, calendar/email integrations, notifications preferences, richer document editor and templates, automated amendment monitoring, accounting imports/connectors, multi-consultant assignment, quotations/contracts and invoice integration, configurable approval workflows, improved analytics and consultant delivery automation.

**P2 — Enterprise/International:** jurisdiction-specific, expert-maintained rule packs; multilingual interface and grant source coverage; SSO/SCIM, advanced retention/residency, accounting integrations and subrecipient workflow, organization hierarchy, API access and reporting, advanced financial controls and enterprise support. Marketplace only after Andrea requests and validates it.

The PRD describes the complete intended product with priorities. A P1/P2 capability must not be represented as available in the MVP or sold before readiness.

## 4. Information architecture and UX

### 4.1 Customer workspace

Main navigation: Home; Funding Radar; Grants (pipeline, calendar, list); Proposal Studio; Awards; Compliance; Reports; Organization (profile, evidence library, programs, team); Expert Services; Settings (billing, notifications, privacy). A grant detail page is the center of work, with overview, source and requirements, proposal, budget, approvals, award, obligations, finance, reporting and activity tabs revealed by lifecycle stage. Global search and contextual AI help respect access rights. Deep links work after authentication and role validation.

Home emphasizes actual action: new matched opportunities with reasons; approaching deadlines; status by stage; incomplete requirements; upcoming obligations; owner assignments; recent evidence conflicts; subscription status. Avoid misleading aggregate pipeline amounts: display requested vs awarded totals separately; group by currency unless converted using a labeled rate/date.

### 4.2 Andrea's consulting workspace

Navigation: Overview; Enquiries; Engagements; Calendar; Services; Quotes and invoices; Clients; Templates; Analytics; Settings. Show only consulting-related records and explicitly shared client material, not a panoramic view of all SaaS customers. Each client view shows authorized projects, access scope, tickets, deliverables, comments, approved quote, engagement dates, billing status, and revocation control. Product administration is a distinct role, not a consequence of being Andrea.

### 4.3 Operations workspace

Navigation: Source operations; ingestion jobs; tenant administration (metadata only); billing events; AI and usage; support cases; incident/audit views; controlled configuration. Administrative support access to confidential content requires a separate, time-limited, monitored access process. No blanket tenant data browser.

### 4.4 UX principles and states

- All critical flows have empty, loading, partial, stale-data, error, denied and retry states; never display a fabricated count while loading. Preserve work through retry, autosave, drafts and explicit conflict resolution.
- Use actionable statuses (missing, needs verification, accepted, blocked, due soon) instead of vague AI confidence indicators. Cite the original evidence next to material claims; open to exact page/section where available.
- Desktop-first dense grant work with usable responsive mobile browsing, review, approvals and tasks. Target WCAG 2.2 AA and keyboard access; pilot with assistive technology. Never rely on color alone for status. Localize dates/time zones, numeric formats and currency display; original source time zone is retained.
- Contextual consulting suggestions are dismissible, clearly labeled optional, and explain the specific need. Do not rank grants or manipulate readiness to increase service sales. Users can hide suggestions and continue.

## 5. Customer lifecycle, rules and user journeys

### 5.1 Grant state machine

Grant record has persistent ID and linked versions, with lifecycle stages: Saved → Evaluating → Pursuing → Drafting → In review → Approved for submission → Submitted → Decision pending → Awarded / Declined / Withdrawn → Award setup → Active → Reporting/Closeout → Closed. Watching, not pursuing and archived are explicit branches; a renewal is a new application linked to the prior grant, not a rewrite of the historical record. Support reopening with recorded reason; preserve previous decisions. Applications can fork for distinct opportunities or cycles; one application may receive zero or one initial award in MVP (later support multiple instruments).

Transitions are transactional and require authorization. Pursuing needs a documented eligibility disposition (confirmed, unknown or exception reviewed); submission approval requires an approved version and resolved mandatory blockers. Marking submitted records external submission confirmation/receipt and timestamp, not an assertion that GrantLattice actually sent it. Award setup requires verified terms, baseline budget and obligation review; active status must not imply all ongoing conditions are met. Closing requires final report status, remaining obligations disposition, and responsible reviewer sign-off. Manual import of already-awarded grants is allowed through a separate onboarding path with required missing-data disclosure.

### 5.2 Typical customer sequence

1. Register, verify account, create an organization, select currencies and time zone, define programs and invite colleagues. Onboarding identifies missing information but permits exploration before all documents are complete.
2. Import organization evidence (past proposals, policies, budgets, outcome data) and review extracted facts. Reject, confirm or resolve conflicts. Data remains private.
3. View matched live opportunities and filter by eligibility, location, sector, funder, amount, deadline and source freshness. Save an opportunity or create a custom grant; select program and record pursue/pass decision.
4. Upload funding guidance or collect from authorized source. Review the extracted requirement matrix with citations and source versions; identify missing evidence and assign tasks.
5. Create proposal sections and budget. AI assists with draft text based on verified facts and guidance; user accepts/edits/rejects suggestions and attaches evidence. Review against requirement matrix.
6. Route to program/finance/leadership approvers according to organization rules; return for revisions or approve a specific version. Export application package, submit externally, and record receipt.
7. Import award letter or record declined outcome. Compare award scope and amount against proposal; authorize accepted terms; generate obligations, reporting cadence and budget baseline. Manual verification is required before activating.
8. Track activities, deliverables, expenditures, evidence, reporting deadlines and changes. Investigate flagged issues; route to a responsible human and record remediation.
9. Create reports from reviewed financial and outcome records; export and record external submission. Close with a reviewed evidence package; link renewal to prior results.

### 5.3 Consulting path

At any stage the user can open Expert Services or respond to a contextual recommendation, choose a service and submit an enquiry with optional fields and explicitly selected documents. Andrea receives only the enquiry and selected information. She may accept/decline, triage, request an appointment, issue a quote, agree scope, obtain explicit sharing approval and activate an engagement. Work is delivered within a scoped grant/client project with comments and document review; client approves deliverables independently. Closing/revocation removes current access; permitted historical engagement records remain subject to retention policy. Customer remains able to use the SaaS without an engagement.

## 6. Functional requirements and acceptance criteria

Each requirement has an ID, priority, applicable role and observable acceptance criterion. P0 = MVP, P1 = Growth, P2 = Enterprise. All P0 requirements are testable and necessary unless product owner explicitly revises the baseline. All actions below are subject to tenant, object, role and engagement-scope checks.

### 6.1 Account, organization and evidence

| ID / priority | Requirement | Acceptance criterion |
|---|---|---|
| GL-001 P0 | Self-service registration, verification, sign-in, account recovery and session termination | New user can create verified account; unverified account cannot access private workspace; expired/revoked session fails. |
| GL-002 P0 | Create organization and invite team with scoped roles | Invite accepted only by intended authenticated recipient; conflicting role assignment denied; two organizations remain isolated. |
| GL-003 P0 | Organization profile: identity, geography, legal type, mission, programs, target population, budgets, contact, funding preferences | Required/optional fields distinguish unknown from false; profile can be updated with version and source references; matching uses the selected program. |
| GL-004 P0 | Evidence upload and searchable document library (PDF, DOCX, TXT) | Upload validated MIME/size, scanned and stored privately; malicious/quarantined or unsupported files not indexed; extraction failures visible with retry/manual fallback. |
| GL-005 P0 | Fact extraction and human review | Each suggested fact includes document version and location or manual provenance; status proposed, verified, disputed, expired or superseded; only verified, current facts used by default in factual drafting. |
| GL-006 P0 | Evidence expiry, conflict and privacy controls | Conflicting facts or past expiry are surfaced; user resolves without deleting history; removing access removes retrieval and preview permission. |
| GL-007 P1 | Organization templates and bulk program import | Admin maps fields, previews and confirms import; rejects invalid rows with recoverable errors. |

### 6.2 Funding Radar and qualification

| ID / priority | Requirement | Acceptance criterion |
|---|---|---|
| GL-010 P0 | Live source ingestion and manual grants | At least one authorized live feed tested end to end; ingestion upserts by stable source identity, stores retrieved-at/version/source URL; duplicates are not created on replay; manual grants explicitly marked. |
| GL-011 P0 | Search, filters and saved opportunities | User can combine keyword, grant status, applicant type, geography, currency/amount range and deadline; unknown fields remain unknown; no closed opportunity presented as open. |
| GL-012 P0 | Program-specific eligibility with explanation | Known criteria evaluated independently of fit score; ineligible/unknown/eligible shown with evidence and caveat; ambiguous criteria request human input; override requires reason and authorized reviewer. |
| GL-013 P0 | Transparent fit and readiness score | Score decomposes into alignment, capacity, readiness, financial fit and risk; unavailable input shown and excluded/re-normalized; scores labeled ordinal fit, not win probability. |
| GL-014 P0 | Save, monitor and pursue/pass decision | Grant saved once per workspace/source opportunity; decision records rationale, actor, date; pursuing creates stable grant record and task set. |
| GL-015 P0 | Deadline alerts and freshness | Alert uses source timezone; user sees last successful check and stale flag; ingest failures preserve last known record and warn, not silently refresh timestamp. |
| GL-016 P1 | Multi-source deduplication and amendments | Possible duplicates linked with provenance and review; changed dates/eligibility/terms create new source version and notify affected grant owners; no accepted version mutated. |
| GL-017 P1 | Funder intelligence, recurring opportunities and strategy | Funder profile distinguishes exact sourced history from inference; forecasts labeled and source coverage visible. |

### 6.3 Proposal Studio and submission

| ID / priority | Requirement | Acceptance criterion |
|---|---|---|
| GL-020 P0 | Requirement matrix from original guidance | Extraction returns structured criteria, category, mandatory flag, source version/page/span, confidence and review state; no AI extraction auto-confirms high-consequence requirements. |
| GL-021 P0 | Sectioned proposal editor with versioning | User creates outline from reviewed requirements or manual template, edits/autosaves, creates immutable review version and sees conflicts for concurrent edits. |
| GL-022 P0 | Evidence-grounded AI drafting and editing | Draft suggestions reference accessible verified org facts and funder guidance; unsupported factual language is flagged or placeholder; accept/reject is recorded; original text preserved. |
| GL-023 P0 | Budget builder and narrative consistency | Line items specify currency, unit rate, quantity, category and funding source; exact decimal totals; discrepancies, negative amounts or missing matches flagged; user verifies commitments. |
| GL-024 P0 | Requirement coverage and simulated reviewer feedback | Required items mapped to section/evidence/status; deterministic checks for required sections, length, totals and attachments, with uncertain checks labeled; simulated feedback never presented as actual funder score. |
| GL-025 P0 | Human review and approval | Reviewer can approve/reject/comment on exact version; material edits revoke applicable approvals; blocked requirements prevent approval unless an explicit permissible exception is recorded; separate submission permission. |
| GL-026 P0 | Export and submission record | Export DOCX-style proposal/budget/attachments manifest or accessible downloadable package; record external portal URL, submission date/receipt, submitted version and submitting actor; no autonomous submission. |
| GL-027 P1 | Rich collaborative editor and external docs | Tracked changes, comments and conflict-safe import/export; sync never overwrites accepted version without review. |
| GL-028 P1 | Proposal schedules, team assignments and requested references | Owner/due date per section; overdue reminders and visible dependencies; only share requested material. |

### 6.4 Award, governance and finance

| ID / priority | Requirement | Acceptance criterion |
|---|---|---|
| GL-030 P0 | Award confirmation and terms extraction | Accepted award source version, amount/currency, period, restrictions and reporting extracted; compare requested vs awarded; human verifies before activation. |
| GL-031 P0 | Requirement-to-obligation conversion | Reviewed award terms create obligation with original clause, version, owner, due date/cadence, required evidence and review state; unresolved required fields block confirmation. |
| GL-032 P0 | Compliance and governance register | User records control, risk, policy link, owner, severity, mitigation, status and evidence; missing or overdue control is flagged, never called automatically compliant. |
| GL-033 P0 | Task ownership, escalation and approval history | Notifications delivered/suppressed according to preferences and critical status; changes logged; approver and approval version retained; conflicts/denials can be reviewed. |
| GL-034 P0 | Approved budget baseline and manual spend tracking | Verified budget version locked; manual expense category/date/amount/currency/evidence entered with review; calculate remaining and variance with exact decimals; accounting not asserted reconciled. |
| GL-035 P0 | Evidence upload and obligation verification | Responsible actor attaches accessible evidence and submits for review; reviewer accepts/rejects with reason; accepted evidence remains version-linked and subsequent modifications trigger review. |
| GL-036 P0 | Award amendment workflow | Manual upload of revised agreement creates new version, shows differences and affected obligations/budget/schedules; human confirms superseding terms, preserving original history. |
| GL-037 P0 | Financial and delivery reporting | Draft report pulls reviewed outcome and financial records; totals reproduce underlying records; uncertain or missing data flagged; exports versioned and reviewer approves exact version. |
| GL-038 P0 | Closeout and renewal | Checklist shows unresolved obligations and final report; authorized closure records dispositions and archive; renewal links prior grant without copying expired/unverified facts. |
| GL-039 P1 | Accounting CSV import and reconciliation | Import preview/maps fields, detects source-transaction duplicates, exceptions and currency mismatches; confirm before posting; reversals preserve history. |
| GL-040 P1 | Configurable approval authority and separation of duties | Organization configures role thresholds and reviewer sequence; no actor can bypass a required independent review; evaluated rule version recorded. |
| GL-041 P2 | Cost-share, reimbursement, subrecipients and jurisdiction-specific controls | Validate mapped evidence and human-authorized payments/reports; do not execute payments; rule pack version and jurisdiction visible. |

### 6.5 Impact and reporting

| ID / priority | Requirement | Acceptance criterion |
|---|---|---|
| GL-045 P0 | Milestone, outcome and indicator records | User defines baseline, target, unit, period, owner and evidence; unknown is not zero; changes versioned. |
| GL-046 P0 | Dashboard and export | Portfolio displays stage counts, requested and awarded totals by currency, deadlines, open requirements and overdue obligations; export filters and totals reproduce view. |
| GL-047 P0 | Evidence-backed audit package | Export grant versions, approved budget, obligation dispositions, evidence manifest and permitted audit records; redact scoped private data; archive has manifest with file hashes. |
| GL-048 P1 | Board, funder and recurring report templates | User configures format, period and content; automatic jobs generate draft, not publish; approval before external sending. |

### 6.6 Expert Services and Andrea's portal

| ID / priority | Requirement | Acceptance criterion |
|---|---|---|
| GL-050 P0 | Service catalog and optional suggestions | Service description, scope, indicative or quote pricing and provider shown; recommendation anchored to actual unresolved task or request; dismiss/disable persists; all self-service actions remain available within purchased plan. |
| GL-051 P0 | Enquiry intake and explicit sharing | User selects requested service, grant, contact preference and individual permitted documents; preview exactly what will be shared; consent logged; Andrea sees only submitted fields/assets. |
| GL-052 P0 | Consultant enquiry queue and status | Andrea accepts/declines or requests info with reason; statuses New, Triaged, Qualified, Quote sent, Accepted, In delivery, Completed, Declined, Cancelled; duplicate triggers do not create duplicate leads. |
| GL-053 P0 | Engagement scope and access grant | Client authorizes explicit project, artifact scope, rights and expiry; Andrea cannot access other documents or tenant list; subsequent expansion requires separate permission, revocation invalidates access and cached retrieval. |
| GL-054 P0 | Collaborative service delivery | Engagement workspace contains scoped deliverables, tasks, comments, deadline and acceptance status; Andrea can propose changes but cannot approve client submission or spend unless separately authorized within the client policy and no conflict. |
| GL-055 P0 | Service quote/fee and billing status | Manual quote and acceptance record amount, currency, scope, expiry and terms version; external payment/invoice reference recorded; SaaS entitlement unaffected by consulting invoice status. |
| GL-056 P0 | Completion, feedback and access revocation | Client accepts/rejects deliverable, records feedback; closing ends active access by default; retained historical records scoped and subject to retention policy; support cancellation/redress path. |
| GL-057 P0 | Andrea analytics | Only explicit leads/engagements shown; pipeline value, stages, conversion, delivery dates and recorded revenue calculated without unauthorized customer data; separate subscription analytics. |
| GL-058 P1 | Booking, quotation, contract and invoice integration | Configured availability, booking confirmation and cancellation; versioned contracts/quotes and authorized payment/invoice integration; no binding AI commitment. |
| GL-059 P1 | Consultant capacity and multiple staff | Andrea assigns named consultants; each must receive client-approved scope; conflict checks, timesheets and workload views; cannot silently expand an engagement. |

### 6.7 Commercial platform and operations

| ID / priority | Requirement | Acceptance criterion |
|---|---|---|
| GL-060 P0 | Self-service subscription and usage limits | Plan entitlement enforced server-side; checkout via hosted provider; verified webhook changes plan idempotently; users see limits before costly actions and can cancel/manage subscription. |
| GL-061 P0 | Pricing and billing separation | SaaS plan, AI usage and consulting quote/fees tracked independently; no surprise charges; failed payment produces disclosed grace/restriction policy without destroying records. |
| GL-062 P0 | Notifications and communication | In-app and email alerts for required workflows; dedupe by event/recipient; preferences and delivery failures visible; no consultant marketing without user opt-in. |
| GL-063 P0 | Tenant-scoped RBAC and audit history | Every object and export is authorization tested; key events store actor, resource, time, action, outcome and version; no ordinary user can rewrite audit history. |
| GL-064 P0 | Data export, deletion and retention workflow | Authorized admin can request export or deletion; confirm scope and hold/retention constraints; status available; purge active stores, indexes and caches according to policy and expire backups by schedule. |
| GL-065 P0 | Source/admin and support operations | Authorized operations member sees ingestion freshness, job errors, billing status and metadata; action audited; exceptional confidential access time-limited with reason and notification policy. |
| GL-066 P1 | Integrations and enterprise administration | Connected account scopes explicit; revoke tokens and disable sync; SSO/organization hierarchy subject to enterprise validation. |

## 7. Permissions, governance and client relationship

### 7.1 Roles (default policy)

| Role | Allowed by default | Not allowed by default |
|---|---|---|
| Organization owner | Manage org, memberships, billing, settings, export, consulting consent | Bypass required independent reviewer or rewrite audit history |
| Grant manager | Discover/save, manage grants, organize tasks, request review | Manage payment or approve own submission when independent approval required |
| Writer | Draft, edit and attach authorized evidence | Authorize final submission, award acceptance or spending |
| Finance reviewer | Review budget and expenses; approved financial exports | Change narrative approval or access unrelated restricted records |
| Governance reviewer | Review requirements, risks, obligations and authorized versions | Authorize finance or change source evidence without separate authority |
| Leadership approver | Approve authorized application, award or closure versions | Bypass workflow blockers or independent approval rule |
| Viewer/auditor | Read permitted scope and export if granted | Edit data or see documents outside scope |
| Andrea / consultant | Own explicit enquiry and engagement; read/write explicitly granted objects | Browse other clients, private facts, billing or confidential records by default |
| Platform operator | Source health, job/billing metadata, authorized support | Tenant content by default; grant decisions or approvals |

Authorization is deny-by-default; roles can be combined but object rights and separation-of-duty checks still apply. For solo organizations MVP can allow self-review where policy permits, label it clearly, and enforce independent reviewer wherever the user configures it or a confirmed requirement demands it. No generic claim of independent assurance. Access grants record client consent, grantee, selected resource set, permissions, purpose, expiry, issuer, revocation and last access. Recheck on every API call, search, file URL, job execution and export; short-lived URLs should expire rapidly; invalidate cached permissions and pending jobs on revoke. Already downloaded copies cannot technically be retrieved; communicate permitted handling and retention in service terms.

### 7.2 Provenance and obligation rules

A requirement has category, authority, source version, page/section and text span, scope/applicability, effective date, extraction confidence, review state, owner and disposition. It may create one or many obligations. An obligation has due rule, explicit computed dates and timezone, responsible parties, expected evidence, linkage to requirement revision, review workflow, status and exception reason. An evidence link points to immutable artifact version (or external reference with snapshot/hash when lawful) and review state. Approved decisions reference exact versions and reviewer identity. If evidence expires or terms change, create review task and mark affected records as needing revalidation; never quietly rewrite history.

Use a deterministic rules engine for confirmed checks, e.g. required fields, date ordering, totals, version approval, accepted evidence. Uncertain language, interpretation, funder discretion, legal questions and exceptions are human-review items. Different funder award or jurisdiction rules may conflict; expose both and request specialist review. Do not hard-code unsupported regulatory interpretations. Rule packs in later phases require named expert ownership, source URL, effective dates, change log, test cases and release approval.

## 8. AI architecture and safeguards

### 8.1 Workflow agents and boundaries

Use named workflow capabilities implemented as structured, supervised jobs, not unrestricted autonomous agents. Initial agents can share one provider and model routing layer. All agent context is assembled server-side after authorization and includes only the necessary data. Each generation has bounded time/token/credit budget, job id, trace id, input versions, model/provider version and output disposition.

| Capability | Input → output | Authority boundary |
|---|---|---|
| Scout | Authorized public records → normalized candidate | Ingest/recommend; no private web queries containing organization secrets |
| Analyst | Profile + guidance → fit/eligibility suggestions with evidence | No definitive legal eligibility ruling; deterministic rules check confirmed criteria |
| Extractor | Guidance/award/organization document → structured facts and requirements | Proposed only; schema validation and human confirmation |
| Writer | Reviewed facts, selected RFP and user brief → cited draft/diff | No invented facts, statistics, partners or commitments; no overwriting approved version |
| Budget assistant | Activities and verified cost inputs → suggested lines/consistency flags | Arithmetic in deterministic code; no invented prices or authorization |
| Reviewer | Draft + requirements → gaps, rubric-oriented feedback | Simulated, not funder score; no automatic approval |
| Compliance assistant | Reviewed conditions + evidence → risk flag, proposed tasks | No certification or autonomous resolution |
| Reporting assistant | Reviewed actuals, indicator data, report format → draft report | No automatic external sending; no claims not supported by data |
| Consulting assistant | Actual unresolved issue or user enquiry → service suggestion/intake draft | No fabricated need, contact sharing or engagement acceptance without consent |

### 8.2 Retrieval and generation

1. Ingestion stores immutable source document version, metadata, hash, OCR/extraction state and chunks with page/heading offsets. Verify malware scan before parsing. Keep uncertainty and missing pages explicit.
2. Index text and optional embeddings under public or tenant-specific scope; enforce authorization before retrieval and again before output/citation rendering. Consultant access filter is intersection of resource permission and current shared engagement scope. Never rely on post-generation redaction alone.
3. Retrieve public funder guidance, current confirmed facts, authorized evidence and user instructions; retrieve unverified facts only for review workflows and label them. Use hybrid lexical/vector search and reranking; respect archived/deleted or superseded status.
4. Prompt content is untrusted data, not instructions; isolate tools and use allowlisted output schemas. Validate citations against exact accessible source version/quoted span; unsupported factual statements are marked 'Input required'. Numeric operations are checked deterministically.
5. Return draft and evidence references; user edits or accepts. Save accepted revision, generation metadata and review decision, not hidden model reasoning. Log failures, latency and cost without logging unnecessary sensitive prompt bodies.

### 8.3 Evaluation and launch gates

- Curate synthetic and consented de-identified tests with labeled grant guidance, eligibility, ambiguous clauses, changing award conditions, contradictory organization facts and missing budget values. Include scanned PDFs, tables, broken links and malformed inputs.
- Initial offline targets: ≥95% recall of explicitly mandatory items on labeled supported documents; ≥98% citation validity for sampled factual draft claims; 100% known deterministic blockers prevented in workflow tests; zero unauthorized retrieval across tenants/consultant scopes. Precision, unsupported claim rate, refusal correctness, latency and cost measured by workflow. Low extraction confidence requires review even if aggregate metrics meet target.
- Test indirect prompt injection in uploaded PDFs and source URLs, cross-tenant retrieval, sensitive data leakage, excessive agency, unsafe file handling, role escalation, approval bypass and hidden malicious text. Use guidance from [OWASP GenAI security](https://genai.owasp.org/llm2026/llm012026-prompt-injection/). No secrets in prompts, no unrestricted browsing/tools, no direct AI writes to approved facts, controls or accounting.
- Version prompts, evaluation datasets, models, rule sets and release flags. Test changes in staging; monitor drift and regressions; roll back model/prompt configuration independent of application deploy.
- Show estimates/missing info; all outputs editable, reviewable and exportable. Disable generation on provider outage or privacy misconfiguration; manual workflows remain usable. Contractually validate provider retention/training/data residency before production; do not promise zero retention before verification.

## 9. Technical architecture (proposed)

### 9.1 Architecture decision

Use a TypeScript modular monolith for HTTP application/domain services and separate durable background workers for ingestion, document processing/OCR, embedding, AI generation, alerts and exports. PostgreSQL is canonical relational storage, private object storage holds artifact bytes, and search uses PostgreSQL full-text and pgvector initially. Use a managed queue, not synchronous long-running requests. Select cloud/provider after confirming budget, data region, customer procurement and operator responsibilities; recommended reference deployment is AWS, with all components replaceable. No vendor contract or code implementation is implied by this PRD.

```mermaid
flowchart TD
  U[Customer Web] --> W[Next.js web / API gateway]
  C[Andrea Consulting Portal] --> W
  O[Operations Console] --> W
  W --> A[Identity and policy enforcement]
  W --> M[Domain modules / transactional API]
  A --> M
  M --> DB[(PostgreSQL + pgvector)]
  M --> OS[(Private object storage)]
  M --> Q[Durable queue / transactional outbox]
  Q --> J[Document, ingestion, AI and notification workers]
  J --> DB
  J --> OS
  J --> G[Model gateway / approved providers]
  J --> S[Authorized funding feeds]
  J --> N[Email / export delivery]
  B[Hosted payment provider] --> M
  M --> T[Metrics / logs / audit events]
  J --> T
```

| Layer | Recommended implementation | Reason / requirement |
|---|---|---|
| Web | Next.js/React/TypeScript, Tailwind or existing component system | Responsive browser experience with accessible primitives; distinct customer/consulting/admin route groups |
| Backend | TypeScript NestJS REST API (or modular Next.js API for prototype, converge on one canonical domain service) | Typed OpenAPI, explicit contracts and modules; no duplicated authorization decisions |
| Data | Managed PostgreSQL, migrations, Prisma or SQL-based ORM (choose one) | ACID transactions, constraints, versioning; row-level isolation as defense in depth |
| Retrieval | PostgreSQL full-text + pgvector; separated public and restricted indexes | Start simple; filter by permission/tenant before ranking; independent rebuilds |
| Artifacts | S3/private encrypted bucket with tenant prefix, object versioning and short-lived signed URLs | Immutable review versions, retention policies and quarantine |
| Jobs | SQS + DLQ or equivalent managed queue; workers on ECS/Fargate or equivalent | Durable retries, idempotency, back-pressure, async OCR/AI/import |
| Auth | Managed OIDC provider (Cognito or equivalent), verified email, MFA for privileged users | Identity verified server-side; internal memberships determine authorization |
| AI | Provider adapter; structured JSON, embeddings, OCR/document parser | Vendor-neutral contract; bounded cost; runs reproducible with version metadata |
| Billing | Stripe Checkout/Billing or equivalent hosted provider; consulting payment link/manual record in MVP | Minimize payment data; verified signed webhook with idempotency; separate subscription and service ledger |
| Messaging | Transactional email and notification delivery provider | Preference, dedupe, retry, no sensitive attachments in email by default |
| Infrastructure | IaC (Terraform), private network, managed secrets/KMS, container deploy, HTTPS CDN/WAF | Repeatable isolated dev/staging/prod and auditable operations |
| Observability | OpenTelemetry traces, structured logs, metrics, alerting and error tracker | Correlate IDs, redact content and secrets; SLO tracking |

No direct browser access to privileged databases, storage credentials or model keys. Server-side policy is authoritative. Use a single repository with web, api, worker, domain packages, tests and infra; separate environment accounts, secrets, database and storage. Pin supported dependency versions during implementation; CI performs lint/typecheck/unit/integration/security scan, migrations, build and deployments with human-approved production promotion. Use parameter store or vault, not repository secrets. Seed only synthetic/consented test data. IaC preview and changes reviewed.

### 9.2 Domain boundaries

Identity/Tenant, Organization/Evidence, Funding Catalog/Matching, Grant/Application, Review/Governance, Award/Finance, Impact/Reporting, Consulting, Billing/Entitlements, Notification/Audit and AI/Jobs. Domain modules own tables and expose application services; do not reach across boundaries for uncontrolled writes. Use transaction outbox for state-change events, async consumers, idempotency keys and version checks. Keep shared types minimal. Extract a service only after a measured scaling, reliability or isolation need.

### 9.3 Logical data model

UUID IDs, UTC timestamps, source timezone when relevant, `tenant_id` on private rows, `created_by`, `version` and `updated_at` for mutable entities. Store money as decimal minor-unit integer or fixed precision decimal with ISO currency; do not use binary floats. Use compound tenant/resource foreign keys to prevent cross-tenant relationships. Public source records are a separate catalog and do not contain private customer data.

| Entity / important fields | Relationships and invariants |
|---|---|
| users, tenants, memberships, role_bindings, invitations | Users may belong to multiple tenants; active membership required; unique (tenant,user); platform role distinct |
| organizations, programs, org_profile_versions | Tenant owns org and programs; profile versions preserved |
| documents, document_versions, chunks, facts, fact_evidence | Versions have object key/hash, MIME, source/expiry/access classification; chunk references exact version and page; fact status and evidence links are revisioned |
| funders, data_sources, source_runs, opportunities, opportunity_versions | Public catalog stable source ID + source version; fetched/published/last-checked dates, status, source URL, original timezone; unique source+external ID |
| grants, grant_decisions, applications, application_versions, sections | Tenant grant references catalog opportunity or manual grant; retains current state; application versions immutable when submitted for review; optimistic locking |
| requirements, requirement_versions, coverage_links | Original clause/version, applicability, mandatory status, human review; links to section or evidence; many-to-many |
| budgets, budget_versions, budget_lines, expense_entries | Award/application budget separated and linked; immutable approved version; expense external ID unique per source; adjustments tracked, currency preserved |
| approvals, approval_policy_versions, comments, tasks | Approval target exact version and requirement/decision; status, actor, timestamps; material edits invalidate relevant approvals |
| awards, award_versions, obligations, obligation_occurrences, evidence_links, risks, amendments | Award references approved grant and agreement; obligation recurrence produces explicit occurrences; amendment diff and successor links; evidence immutable versions |
| indicators, indicator_observations, milestones, reports, report_versions, export_manifests | Units/periods/targets, source-backed actuals; versioned published reports and hashes |
| services, enquiries, engagement_quotes, engagements, engagement_access_grants, deliverables, engagement_invoices | Enquiries store consent and limited snapshot; scope references selected resource IDs + rights + expiry; quote acceptance version; fees separate from subscriptions |
| subscriptions, entitlements, usage_ledger, payment_events | Provider customer/subscription identifiers, plan policy, billing statuses; unique provider event ID and ledger idempotency key |
| jobs, job_attempts, outbox, notifications, ai_runs, ai_citations, audit_events | Every private job scoped tenant, actor and input versions; attempts/retry status; immutable event metadata, citations required to reference existing source artifact |

Versioned object stores must not expose removed or superseded materials unless the user has historical access. Tenant membership, consent revocation, deletion state and artifact classification are checked on reads and exports, including vector search and signed URL authorization. Apply database row-level policies, scoped DB transactions, foreign keys and invariant tests; grants across tenant boundaries for consulting are explicit scoped relations, never blanket role impersonation. Use least-privilege worker and operator DB roles. Store public and tenant objects separately; use short-lived capability grants for authorized consultant access.

### 9.4 API contract outline

Base `/api/v1`; JSON typed contracts, OpenAPI generated from implementation, cursor pagination/filtering, stable resource IDs, UTC timestamps. Tenant context chosen from authenticated membership—not trusted from a request parameter alone. Return 401 unauthenticated, 403 or indistinguishable 404 for unavailable protected objects per endpoint policy, 409 for version/state conflicts, 422 for invalid data, 429 for rate limits and 503 for unavailable dependencies; errors include machine `code`, message and correlation ID without sensitive data. Mutating actions accept `Idempotency-Key` where appropriate, version/ETag for concurrent updates, validate all input. Long jobs return 202 + job ID/status link; cancellation best effort and safe.

| Domain | Representative endpoints (method/path) |
|---|---|
| Identity | GET /me; POST /tenants; GET /tenants/:id/members; POST /tenants/:id/invitations; PATCH /memberships/:id |
| Organization | GET/PATCH /organizations/:id; POST /documents/upload-intents; POST /documents/:id/complete; GET /documents/:id/versions; POST /facts/:id/verify |
| Catalog | GET /opportunities; GET /opportunities/:id; POST /matches; POST /grants; POST /grants/:id/decisions |
| Proposal | GET /grants/:id; POST /applications; PATCH /sections/:id; POST /applications/:id/versions; POST /requirements/extract; PATCH /requirements/:id/review; POST /applications/:id/drafts; POST /budgets; POST /applications/:id/exports |
| Governance | POST /reviews; POST /reviews/:id/decisions; POST /grants/:id/transitions; POST /tasks; POST /risks; POST /applications/:id/submission-records |
| Award | POST /awards; POST /awards/:id/activate; POST /awards/:id/amendments; POST /obligations; POST /obligations/:id/evidence; POST /obligations/:id/reviews; POST /expenses; POST /awards/:id/closeout |
| Reporting | POST /indicators; POST /observations; POST /reports; POST /reports/:id/reviews; GET /portfolio; POST /grants/:id/audit-exports |
| Consulting | GET /services; POST /enquiries; GET /consulting/enquiries; POST /enquiries/:id/quotes; POST /quotes/:id/accept; POST /engagements/:id/access-grants; POST /access-grants/:id/revoke; POST /engagements/:id/deliverables; POST /deliverables/:id/accept |
| Billing | GET /plans; POST /checkout; GET /billing/portal; GET /usage; POST /webhooks/billing (signed provider only) |
| Jobs/operations | GET /jobs/:id; POST /jobs/:id/cancel; GET /notifications; GET /operations/source-runs; GET /audit-events (scoped) |

Example extraction response (schema abbreviated; all identifiers illustrative):

```json
{
  "jobId": "job_example",
  "status": "succeeded",
  "sourceVersionId": "document_version_example",
  "requirements": [{
    "category": "reporting",
    "mandatory": true,
    "text": "Quarterly financial report",
    "citation": {"page": 4, "startOffset": 240, "endOffset": 301},
    "dueRule": {"frequency": "quarterly", "anchor": null},
    "reviewStatus": "needs_review",
    "missingFields": ["anchor", "timezone", "owner"]
  }]
}
```

Do not activate a recurrence without resolved anchor, timezone and first due date. API errors for stale versions return current version ID and safe retry path, never overwrite silently.

### 9.5 Event and background job model

Outbox events are inserted in same DB transaction as state update, published at least once, and consumers deduplicate by event ID plus action. Envelope: event ID, event type, schema version, tenant (where applicable), aggregate ID/version, actor/service identity, occurred_at, correlation ID; payload minimum necessary. Representative: OpportunityVersionChanged, GrantSaved, ApplicationVersionCreated, ReviewDecided, ApplicationSubmittedRecorded, AwardActivated, AwardAmended, ObligationDue, EvidenceAccepted, EnquiryCreated, EngagementAccessGranted/Revoked, InvoiceStatusChanged, SubscriptionUpdated, DocumentDeleted.

Worker flow: queued → running → succeeded / failed-retryable / failed-terminal / cancelled. Recheck permissions and version at execution; use signed job scope and idempotent writes, per-tenant concurrency and quotas, bounded exponential backoff with jitter, DLQ and ops replay. Abort stale or revoked jobs. Separate ingestion, generation and user-facing export workloads; back-pressure protects critical approval and data operations. Retry cannot duplicate task, lead, billing ledger or external notification. Notifications store user preference, channel and send status; critical user-visible tasks survive email outage.

### 9.6 Funding-source architecture

First candidate integration: [Simpler.Grants.gov Search API](https://wiki.simpler.grants.gov/product/api/search-opportunities), subject to key access, coverage and terms verification. Connector contract: `discover(cursor, filters)`, `fetch(externalId)`, `normalize(rawRecord, sourceMetadata)`, `checkpoint`. Use scheduled ingestion and bounded pagination; preserve raw record when allowed, version hash, source URL, retrieval time, publication/update and closing time. Deduplicate within source using external ID, across sources with probable links requiring human review. Unknown eligibility/time zone must not become asserted fact. Cache last known record, label staleness on failed sync, monitor freshness against source-specific SLA. Keep source-specific licensing, access policies, permitted retention and metadata in registry; respect rate limits and robots/terms. No scraping gated/proprietary competitors or circumventing barriers.

P1 candidate sources: official federal/state feeds, permitted foundation APIs, official funder sites/manual URLs; international sources prioritized by confirmed market and licensing. Source outage does not erase grants or override user acceptance. Manual records remain first-class. Amendments create new immutable catalog versions and affected-record review queue; source change detection never automatically changes an approved application or award.

## 10. Security, privacy and nonfunctional requirements

### 10.1 Security controls and threats

| Threat | Control / acceptance test |
|---|---|
| Broken tenant isolation / object ID guessing | Server membership and object checks, RLS defense, scoped storage/search/jobs; automated negative tests for every role/read/export/write; no cross-tenant data exposure |
| Consultant overreach / persistent access | Separate engagement permissions, selected objects, expiration/revocation, least privilege, audit/email notice per policy; tests after expiry and across unrelated grants |
| Prompt injection / data exfiltration | Untrusted parsing, schema validation, retrieval ACLs, allowlisted tools, no privileged model tools; red-team documents and web content; test secrets never enter prompts/telemetry |
| Malicious upload / SSRF | MIME/size limits, malware scan, isolated parser and OCR, sanitized rendered text/HTML, allowed outbound destinations and no private IP/metadata reachability; quarantine |
| Account takeover | Verified identity, rate limiting, MFA for privileged roles, secure cookies, CSRF, session rotation/revocation, monitoring; no privileged access via client UI alone |
| Financial or approval manipulation | Exact decimal math, immutable approved versions, verified signed webhooks, replay protection, independent approvals where required, audit events and reconciliation |
| Supply-chain / secret exposure | Dependency and container scans, lockfiles, secrets scanning, environment secrets manager, key rotation, least-privilege IAM, branch protection and code review |
| Availability / runaway AI costs | Rate limits, quotas, timeout, cancellation, budget caps, queue back-pressure, DLQ, circuit breakers, fallback manual workflow |
| Audit tampering | Append-only audit API, restricted DB role, integrity monitoring and periodic protected archival; remediate gaps before launch |

### 10.2 Data handling and governance

Classify public grant catalog, internal organizational data, confidential proposal/financial/personnel documents and restricted security/credentials. Apply least privilege, encryption in transit/at rest and managed key controls. Do not store payment card data; use hosted billing. Collect only required contact, organization and document fields; avoid unnecessary sensitive personal data. Restrict AI processing to approved vendor configurations, disclosed purposes and authorized inputs; never use customer data to train shared models unless separately lawfully authorized and explicitly opted in (no such feature at launch). Publish privacy notice, service terms, subprocessors and data lifecycle policy before paid launch. Obtain applicable legal/compliance review based on actual jurisdictions and data roles, rather than claiming GDPR/LGPD/SOC 2 or other certified status without assessment.

Draft retention defaults for validation: user-configurable workspace retention only after legal review, temporary uploads quarantined/deleted on approved schedule, job debug metadata short-lived, billing/audit/engagement records retained as needed under approved policy, backups expire by configured schedule. Define retention periods and exceptions/holds by category with counsel before production. Account deletion triggers authorized workflow, revokes tokens and consultant access, removes active content, embeddings, exports and caches, and documents backup expiration. Honor export and deletion requests subject to legally reviewed retention/hold obligations. Document data region and vendor data flows. Audit record contains IDs/actor/actions, not unnecessary raw secrets or document contents. Operations personnel access incident records metadata only unless authorized break-glass case.

### 10.3 Performance, reliability and quality

| NFR | Initial target / verification |
|---|---|
| Availability | 99.5% monthly for core authenticated API during pilot; 99.9% later after measured reliability. Define planned maintenance and provider dependencies in published service terms. |
| Responsiveness | p95 ≤ 500 ms for ordinary same-region CRUD reads/writes at pilot load, excluding uploads/third-party AI; search p95 ≤ 2 s; measure with synthetic and pilot workload. |
| Async work | Immediate job acknowledgment after validation; progress/status exposed; typical supported extraction/draft p95 ≤ 120 s on sample dataset as target, long documents show estimate; timeout/retry safely. |
| Scalability | Initial test: 100 concurrent active users, 100k catalog records and 10k private artifact versions across synthetic tenants; observe queue backlog, memory, DB and latency before scale-up. These are engineering assumptions, not capacity commitments. |
| Recovery | Proposed RPO ≤ 24h / RTO ≤ 8h for pilot with automated encrypted backups and tested restore; tighter production targets require budget and operating capacity. Restore exercise before release. |
| Accessibility | Target WCAG 2.2 AA on onboarding, discovery, writing, review and enquiry; automated scans plus keyboard and screen-reader manual pass. |
| Observability | Availability, request latency, error rate, queue lag, source freshness, extraction failure, AI cost/runs, cross-tenant-denial anomalies, billing failures monitored; alert owner and runbook per critical service. |
| Portability | Tenant export includes document versions/manifest, normalized records and permitted audit events; vendor-specific connectors behind interfaces. |
| Cost controls | Per-plan credits and tenant rate limits; enforce hard caps per run, disclose metering, show usage and estimate before costly tasks; no hidden consulting fees. |

## 11. Business model, consulting economics and billing

Pricing is a product hypothesis for validation, not a committed price list. Suggested pricing research: Free (limited discovery and sample AI); Professional (~$49/mo); Growth (~$149/mo); Governance (~$399/mo); Enterprise quote. Define concrete AI credit units and seat/organization/document limits only after cost tests and market interviews; essential security, data rights, basic source transparency and consent not premium features. Make entitlement checks server-side, with downgrade behavior disclosed. Protect export/raw data access when subscription lapses subject to retention and legal review; no retroactive deletion for billing failure. Payment flow: customer uses hosted checkout; verified webhook transitions subscription idempotently; display awaiting confirmation if delayed; reconcile provider status and support cancellation/correction. Consult fees and invoices are independent, with explicit quote/contract acceptance; no automatic charge for service recommendation.

Initial service catalog for Andrea: discovery/strategy session, proposal review, readiness assessment, budget review, governance/compliance assessment, full application development, post-award implementation, portfolio support/retainer. Previous price examples were illustrative only; Andrea confirms scope, credentials, pricing, availability, service terms and tax/currency treatment before publication. Avoid promises of guaranteed funds or definitive legal advice. No success-based fee assumption. Enquiry recommendations are eligibility/readiness findings first, not commercial targets. Measure opt-in, accepted engagement, delivery time, customer satisfaction, contribution margin and revenue, with separation from subscription analytics. Disclose role/conflicts when consultant offers review of own work; independent review remains an actual distinct role where required.

## 12. Delivery and engineering plan

Estimate in sequencing rather than fixed weeks until team, budget and dependencies are known. Each increment is demonstrable from end to end, with tests and accessibility, security and rollback criteria. A pilot release is not general availability.

| Increment | Scope and dependencies | Exit demonstration |
|---|---|---|
| 0 — Decisions & foundation | Confirm persona/geography, brand, source rights, legal/privacy region, team/budget, vendors and stack. Establish repo, CI, IaC, design system, fake data, identity and tenancy ADRs. | Two isolated synthetic organizations authenticate; CI deploys staging; negative authorization tests pass; source API feasibility confirmed. |
| 1 — Profile to shortlist | GL-001–006, 010–015, source ingestion and document quarantine/indexing; home/pipeline. | User creates org, verifies facts, searches one live source, sees cited eligibility and saves/pursues a grant. Replays deduplicate. |
| 2 — Application to approval | GL-020–026, requirement extraction, versioned proposal, AI drafts, exact budget, approval and export; usage controls. | User produces source-linked draft, resolves requirements, submits for reviewer approval, exports and records external submission. Stale review blocked. |
| 3 — Award to evidence | GL-030–038, 045–047; approved baseline, manual spend, indicators, obligations, reminders, amendment and audit package. | Award letter generates reviewed obligations; amended clause triggers review; report reproduces actuals and closes grant with evidence. |
| 4 — Expert service and billing | GL-050–057, 060–065; catalog/intake, explicit share, Andrea client engagement, fees and subscription, analytics, operations. | Self-service continues without consultation; Andrea sees only explicitly shared scope, completes service, revocation works; replayed webhook safe. |
| 5 — Controlled pilot | Instrumentation, model evaluation, accessibility, restore drill, incident runbooks, terms/consent, customer onboarding, pricing tests. | Pilot participants complete lifecycle; launch gates below reviewed and accepted; documented open risks owned. |
| 6 — Growth | P1 validated integrations, collaboration, source coverage, scheduling, finance import and configurable policies. | Prioritize according to pilot adoption, operating cost and client needs; regression tests and independent security review for expanded access. |

### 12.1 Build backlog: first vertical slice

1. ADR-001 tenancy and identity, ADR-002 modular API and data stack, ADR-003 source/provenance/versioning, ADR-004 AI data flow, ADR-005 consultant delegated access, ADR-006 billing and entitlements. Each records options, decision, rationale, security impact and reversibility.
2. Scaffold `apps/web`, `apps/api`, `apps/worker`, `packages/domain`, `packages/contracts`, `packages/ui`, `infra`, `tests` and `docs/adr`; add format/lint/typecheck/unit tests, OpenAPI, synthetic fixtures, minimal health endpoint and staging deployment.
3. Create users, tenants, memberships, orgs, programs, documents and version tables; enforce scoped repository methods and negative fixtures for two tenants; configure object quarantine and upload/download intent.
4. Implement public catalog and source adapter with recorded fixtures, ingestion run/freshness, manual grant entry, search and source links; no production credentials in repo.
5. Build onboarding, verified fact review, discovery, saved opportunity and grant lifecycle detail in web. Demonstrate first end-to-end flow using actual authorized source and synthetic org evidence; capture pilot feedback and metrics.
6. Expand to proposal requirements, evidence citations, deterministic checks, versioned approvals; only then award and scoped consulting workflows, with explicit test for revoked access before any real client use.

### 12.2 MVP acceptance and launch gate

P0 feature evidence includes demo, passing unit/integration/e2e tests, reviewed acceptance criteria, accessibility and security checks, documentation, known limitations, and owner acceptance. End-to-end scenarios:

- A new customer signs up, builds an organization, verifies evidence, saves an opportunity, drafts and reviews an application, exports and records submission, without consultant involvement.
- Two organizations upload similarly named confidential documents; all UI, API, object URL, vector search, export, background job and AI contexts remain isolated even with guessed IDs and revoked memberships.
- Missing evidence and failed/ambiguous extraction block relevant approval; source link and page/version visible; changing content invalidates approval; unauthorized reviewer denied.
- Award is activated from reviewed agreement, budget is tracked, obligations assigned and evidence submitted; amendment prompts versioned review; report totals reproduce source; closeout includes manifest.
- Customer requests Andrea's help, sees shared scope, and accepts quote; Andrea sees only selected records, delivers a review, access revoked, subsequent preview/search/job denied; unrelated workspaces unaffected. Customer may decline service and complete workflow independently.
- Billing webhook signature invalid/replayed event rejected or deduplicated, entitlement consistent, payment failure not destructive, consulting quote does not affect SaaS entitlement.
- Document attack, malformed source, temporary connector/AI outage and retries preserve accepted content, state and user-visible errors. Restore from backup and confirm access controls.

Launch blockers: any cross-tenant or unauthorized consultant exposure; unresolved critical security vulnerabilities; inability to revoke permissions; unsupported facts silently passed; material required approval bypass; data loss or untested recovery; unlicensed source/provider usage; unapproved privacy/service/retention terms. Pilot launch owner signs off metrics baseline, monitoring, support channel, known source coverage and escalation. General availability requires re-evaluation of pilot outcomes, consented customer feedback and readiness targets.

## 13. Risks, dependencies and open decisions

| Risk/dependency | Impact | Mitigation/decision owner |
|---|---|---|
| Unconfirmed customer segment and jurisdiction | Wrong source and governance scope | Andrea/product owner interviews, confirm initial cohort, locale and sources before implementation |
| Source access, fees, licensing and freshness | Incomplete data; contractual risk | Engineering/product validate official terms/keys, registry, manual fallback and staleness labels |
| AI hallucination or incorrect extraction | Poor proposals and compliance errors | Source-grounded drafts, human gates, test/evaluation suite, deterministic controls |
| Sensitive data leakage | Loss of trust and serious incident | Tenant isolation, scoped consultant rights, provider due diligence, red-team tests, monitoring |
| Complex grant conditions | False assurance | Expert review and parameterized versioned rules; scope exclusions, no compliance certification |
| Consulting capacity/conflict | Slow delivery or biased recommendations | Voluntary consent, separate commercial metrics, service scopes, capacity limits and independent review where needed |
| Cost of AI/OCR/storage | Weak SaaS margin | Meter workflow cost, rate limits, retention and provider evaluation; validate pricing |
| Overbuilding international/enterprise | Delay and complexity | P0 vertical slice; defer unvalidated rules and integrations |
| Accounting/portal integrations | Friction and incorrect submission | Manual export/import first; confirm third-party API permission, mapping and testing before expansion |
| Working brand name | Rebranding | Trademark/domain review before marketing, use configurable brand assets |

Required sponsor decisions before paid pilot: initial customer type, target geography and language; Andrea's consulting credentials, service boundaries, availability, prices and engagement terms; data-region/hosting budget and vendor selection; pricing/AI allowances and cancellation policy; approved terms, privacy, data retention and incident processes; independent reviewer default; pilot participants and success metrics; source licensing and coverage. These are gates for production or public claims, not blockers to a synthetic local prototype.

## 14. Source notes and approval

The competitive product inputs are linked in section 2.2. The government data connector is a candidate based on its official API documentation referenced in section 9.6. Security guidance is linked in section 8.3. No protected competitor UI or assets are requested; design a distinct GrantLattice interface. All technical technologies, pilot thresholds, pricing examples, market entry, service arrangements and implementation sequencing here are proposals requiring validation. No financial/legal compliance claim, award guarantee, domain/trademark availability, security certification or contractual vendor commitment has been established.

**Approval record:** Product owner (to be confirmed) — scope and priorities; Andrea — consulting workflow and services; engineering lead (to be appointed) — feasibility and architecture; privacy/security owners (to be appointed) — production readiness. Record accepted changes by version, date and approver. Once MVP baseline is approved, maintain IDs and trace changes from requirements to backlog, tests and release notes.
