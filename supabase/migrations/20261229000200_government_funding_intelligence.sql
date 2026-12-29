-- Staging only: reviewed state, county and municipal funding discovery.
-- A single statement, with in-memory JSON rather than a session-scoped temp table.
-- Safe to rerun after an interrupted attempt; preserve existing opportunities and their saved grants.
DO $government_migration$
DECLARE
 seed jsonb := $seed$
[
 {
  "id": "ca-grants-portal",
  "state": "CA",
  "type": "State government",
  "title": "California Grants Portal",
  "funder": "California State Library",
  "url": "https://www.grants.ca.gov/",
  "kind": "directory",
  "mode": "portal",
  "areas": [
   {
    "state": "CA",
    "label": "California statewide",
    "wide": true,
    "aliases": [
     "California statewide"
    ],
    "jurisdiction": "state"
   }
  ],
  "topics": [
   "education",
   "health",
   "housing",
   "environment",
   "community development",
   "arts",
   "workforce",
   "research",
   "food security",
   "youth and families"
  ],
  "eligibility": "Applicant type and geographic restrictions vary by listing; confirm grants versus loans.",
  "description": "Central state-agency catalog with application details and links to the issuing agency.",
  "note": "Official discovery directory; not an application or a published award amount.",
  "opens": null,
  "deadline": null,
  "amount": null,
  "tz": null,
  "tags": [],
  "reviewed_on": "2026-12-29"
 },
 {
  "id": "ny-cfa",
  "state": "NY",
  "type": "State government",
  "title": "Consolidated Funding Application",
  "funder": "New York State",
  "url": "https://apps.cio.ny.gov/apps/cfa/",
  "kind": "directory",
  "mode": "portal",
  "areas": [
   {
    "state": "NY",
    "label": "New York statewide",
    "wide": true,
    "aliases": [
     "New York statewide"
    ],
    "jurisdiction": "state"
   }
  ],
  "topics": [
   "community development",
   "workforce",
   "environment",
   "arts",
   "housing"
  ],
  "eligibility": "Eligibility differs across CFA programs and regions.",
  "description": "A state portal that consolidates access to funding programs, including economic development.",
  "note": "Check available programs and their own deadlines; this is not an open grant.",
  "opens": null,
  "deadline": null,
  "amount": null,
  "tz": null,
  "tags": [],
  "reviewed_on": "2026-12-29"
 },
 {
  "id": "il-gata",
  "state": "IL",
  "type": "State government",
  "title": "Catalog of State Financial Assistance and grant management",
  "funder": "Illinois Governor's Office of Management and Budget",
  "url": "https://grants.illinois.gov/",
  "kind": "directory",
  "mode": "portal",
  "areas": [
   {
    "state": "IL",
    "label": "Illinois statewide",
    "wide": true,
    "aliases": [
     "Illinois statewide"
    ],
    "jurisdiction": "state"
   }
  ],
  "topics": [
   "education",
   "health",
   "housing",
   "environment",
   "community development",
   "arts",
   "workforce",
   "research",
   "food security",
   "youth and families"
  ],
  "eligibility": "Registration and program-specific eligibility may apply.",
  "description": "Official statewide grant catalog and grantee resources.",
  "note": "Use the state catalog for specific funding notices; no award is implied.",
  "opens": null,
  "deadline": null,
  "amount": null,
  "tz": null,
  "tags": [],
  "reviewed_on": "2026-12-29"
 },
 {
  "id": "wa-fundhub",
  "state": "WA",
  "type": "State government",
  "title": "FundHubWA climate and clean energy funding",
  "funder": "State of Washington",
  "url": "https://fundhub.wa.gov/funding-opportunities/",
  "kind": "directory",
  "mode": "portal",
  "areas": [
   {
    "state": "WA",
    "label": "Washington statewide",
    "wide": true,
    "aliases": [
     "Washington statewide"
    ],
    "jurisdiction": "state"
   }
  ],
  "topics": [
   "environment",
   "workforce",
   "community development"
  ],
  "eligibility": "Applicant eligibility is listed per funding item. The directory includes grants and other financial instruments.",
  "description": "State-maintained directory for climate, resilience and energy funding.",
  "note": "Verify funding instrument, deadline and geography for each opportunity.",
  "opens": null,
  "deadline": null,
  "amount": null,
  "tz": null,
  "tags": [],
  "reviewed_on": "2026-12-29"
 },
 {
  "id": "tx-tdhca-nofas",
  "state": "TX",
  "type": "State government",
  "title": "Housing and community affairs funding notices",
  "funder": "Texas Department of Housing and Community Affairs",
  "url": "https://www.tdhca.texas.gov/notices-funding-availability-nofas",
  "kind": "directory",
  "mode": "portal",
  "areas": [
   {
    "state": "TX",
    "label": "Texas statewide",
    "wide": true,
    "aliases": [
     "Texas statewide"
    ],
    "jurisdiction": "state"
   }
  ],
  "topics": [
   "housing",
   "community development",
   "food security"
  ],
  "eligibility": "Each notice specifies applicant organizations, service area and funding terms.",
  "description": "Official notices for housing, homelessness and related activities.",
  "note": "Check each NOFA for current applications; directory only.",
  "opens": null,
  "deadline": null,
  "amount": null,
  "tz": null,
  "tags": [],
  "reviewed_on": "2026-12-29"
 },
 {
  "id": "tx-esg",
  "state": "TX",
  "type": "State government",
  "title": "Emergency Solutions Grants (ESG) Program",
  "funder": "Texas Department of Housing and Community Affairs",
  "url": "https://www.tdhca.texas.gov/esg-funding",
  "kind": "program",
  "mode": "portal",
  "areas": [
   {
    "state": "TX",
    "label": "Texas statewide",
    "wide": true,
    "aliases": [
     "Texas statewide"
    ],
    "jurisdiction": "state"
   }
  ],
  "topics": [
   "housing",
   "community development"
  ],
  "eligibility": "General-purpose local governments and private 501(c)(3) nonprofits; regional and program requirements apply.",
  "description": "Supports shelter, homelessness prevention, rapid rehousing and outreach activities.",
  "note": "Check the applicable regional allocation and notice; no active window verified.",
  "opens": null,
  "deadline": null,
  "amount": null,
  "tz": null,
  "tags": [
   "nonprofit",
   "government"
  ],
  "reviewed_on": "2026-12-29"
 },
 {
  "id": "fl-arts-gps",
  "state": "FL",
  "type": "State government",
  "title": "General Program Support — arts and culture",
  "funder": "Florida Department of State, Division of Arts and Culture",
  "url": "https://dos.fl.gov/cultural/grants/grant-programs/general-program-support/",
  "kind": "program",
  "mode": "closed",
  "areas": [
   {
    "state": "FL",
    "label": "Florida statewide",
    "wide": true,
    "aliases": [
     "Florida statewide"
    ],
    "jurisdiction": "state"
   }
  ],
  "topics": [
   "arts",
   "education"
  ],
  "eligibility": "Florida tax-exempt nonprofits or qualifying public entities; specific program rules apply.",
  "description": "Program support for cultural and arts organizations.",
  "note": "FY 2027–2028 applications are closed; next deadline not announced.",
  "opens": null,
  "deadline": null,
  "amount": null,
  "tz": null,
  "tags": [
   "nonprofit",
   "government"
  ],
  "reviewed_on": "2026-12-29"
 },
 {
  "id": "fl-dep-319",
  "state": "FL",
  "type": "State government",
  "title": "Clean Water Act Section 319(h) nonpoint-source funding",
  "funder": "Florida Department of Environmental Protection",
  "url": "https://gsi.floridadep.gov/funding/",
  "kind": "program",
  "mode": "rolling",
  "areas": [
   {
    "state": "FL",
    "label": "Florida statewide",
    "wide": true,
    "aliases": [
     "Florida statewide"
    ],
    "jurisdiction": "state"
   }
  ],
  "topics": [
   "environment",
   "education"
  ],
  "eligibility": "Florida projects; verify applicant requirements and allowable activities with the administering program.",
  "description": "Funding for qualifying water-quality improvement, monitoring and educational projects.",
  "note": "The state funding page states proposals may be submitted year-round; verify current availability.",
  "opens": null,
  "deadline": null,
  "amount": null,
  "tz": null,
  "tags": [],
  "reviewed_on": "2026-12-29"
 },
 {
  "id": "ga-cjcc",
  "state": "GA",
  "type": "State government",
  "title": "Criminal justice and victim services grant opportunities",
  "funder": "Georgia Criminal Justice Coordinating Council",
  "url": "https://cjcc.georgia.gov/grants",
  "kind": "directory",
  "mode": "portal",
  "areas": [
   {
    "state": "GA",
    "label": "Georgia statewide",
    "wide": true,
    "aliases": [
     "Georgia statewide"
    ],
    "jurisdiction": "state"
   }
  ],
  "topics": [
   "community development",
   "health",
   "youth and families"
  ],
  "eligibility": "State agencies, local governments and nonprofits depending on solicitation; not individual applicants.",
  "description": "State and administered federal justice and victim-services grant notices.",
  "note": "Review the available solicitations and their separate deadlines.",
  "opens": null,
  "deadline": null,
  "amount": null,
  "tz": null,
  "tags": [
   "nonprofit",
   "government"
  ],
  "reviewed_on": "2026-12-29"
 },
 {
  "id": "ma-mdi-spark-2027",
  "state": "MA",
  "type": "State government",
  "title": "FY2027 Downtown Initiative Spark Grant",
  "funder": "Massachusetts Executive Office of Economic Development",
  "url": "https://www.mass.gov/doc/fy27-mdi-spark-grant-program-pilot-round-request-for-proposals-rfp/download",
  "kind": "opportunity",
  "mode": "window",
  "areas": [
   {
    "state": "MA",
    "label": "Massachusetts statewide",
    "wide": true,
    "aliases": [
     "Massachusetts statewide"
    ],
    "jurisdiction": "state"
   }
  ],
  "topics": [
   "community development",
   "arts",
   "workforce"
  ],
  "eligibility": "Municipal governments and local nonprofit partners such as downtown organizations; nonprofit applicants should demonstrate a municipal partnership.",
  "description": "Small-scale purchases and public-space improvements that support downtown vitality.",
  "note": "Published window Dec 1, 2026–Jan 13, 2027 at 11:59 p.m.; up to $25,000 per grant.",
  "opens": "2026-12-01",
  "deadline": "2027-01-13",
  "amount": 25000,
  "tz": null,
  "tags": [
   "nonprofit",
   "government"
  ],
  "reviewed_on": "2026-12-29"
 },
 {
  "id": "ny-doh-breast-cancer-20849",
  "state": "NY",
  "type": "State government",
  "title": "RFA 20849 — Institutional support for breast cancer research and education",
  "funder": "New York State Department of Health",
  "url": "https://healthweb-back.health.ny.gov/funding/rfa/20849/",
  "kind": "opportunity",
  "mode": "deadline",
  "areas": [
   {
    "state": "NY",
    "label": "New York statewide",
    "wide": true,
    "aliases": [
     "New York statewide"
    ],
    "jurisdiction": "state"
   }
  ],
  "topics": [
   "health",
   "research",
   "education"
  ],
  "eligibility": "Institutional applicant requirements in RFA and addendum; verify eligibility and SFS registrations.",
  "description": "Funding solicitation for institutional breast cancer research and education programs.",
  "note": "RFA released Nov 13, 2026; applications due Jan 6, 2027, 4 p.m. through SFS.",
  "opens": null,
  "deadline": "2027-01-06",
  "amount": null,
  "tz": null,
  "tags": [],
  "reviewed_on": "2026-12-29"
 },
 {
  "id": "fl-md-cbo",
  "state": "FL",
  "type": "County government",
  "title": "Community-Based Organization human and social services grants",
  "funder": "Miami-Dade County Office of Management and Budget",
  "url": "https://www.miamidade.gov/global/management/community-based-organization-grant-program.page",
  "kind": "program",
  "mode": "closed",
  "areas": [
   {
    "state": "FL",
    "label": "Miami-Dade County",
    "wide": false,
    "aliases": [
     "Miami-Dade County",
     "Miami-Dade"
    ],
    "jurisdiction": "county",
    "county_fips": "12086"
   }
  ],
  "topics": [
   "health",
   "community development",
   "youth and families"
  ],
  "eligibility": "County-serving 501(c)(3) organizations; no active CBO2425 round.",
  "description": "County program for nonprofit human and social services.",
  "note": "The source explicitly says CBO2425 was canceled; use county Grant Mail for future announcements.",
  "opens": null,
  "deadline": null,
  "amount": null,
  "tz": null,
  "tags": [
   "nonprofit"
  ],
  "reviewed_on": "2026-12-29"
 },
 {
  "id": "fl-md-cultural-cg-2027",
  "state": "FL",
  "type": "County government",
  "title": "Community Grants — listed fourth-quarter FY2026–27 deadline",
  "funder": "Miami-Dade County Department of Cultural Affairs",
  "url": "https://www.miamidadearts.com/community-grants-cg-program",
  "kind": "opportunity",
  "mode": "upcoming",
  "areas": [
   {
    "state": "FL",
    "label": "Miami-Dade County",
    "wide": false,
    "aliases": [
     "Miami-Dade County",
     "Miami-Dade"
    ],
    "jurisdiction": "county",
    "county_fips": "12086"
   }
  ],
  "topics": [
   "arts",
   "community development"
  ],
  "eligibility": "Nonprofit cultural or community organizations; event/program requirements and request tiers vary.",
  "description": "Quarterly cultural project and events grants.",
  "note": "Fourth-quarter deadline listed as Feb 18, 2027; earlier quarter marked on hold. Verify the application is accepting requests. Maximum requests differ by program tier.",
  "opens": null,
  "deadline": "2027-02-18",
  "amount": 15000,
  "tz": null,
  "tags": [
   "nonprofit"
  ],
  "reviewed_on": "2026-12-29"
 },
 {
  "id": "fl-md-environment",
  "state": "FL",
  "type": "County government",
  "title": "Environmental Enhancement and Education Grants",
  "funder": "Miami-Dade County",
  "url": "https://www.miamidade.gov/global/service.page?Mduid_service=ser153511904736332",
  "kind": "program",
  "mode": "portal",
  "areas": [
   {
    "state": "FL",
    "label": "Miami-Dade County",
    "wide": false,
    "aliases": [
     "Miami-Dade County",
     "Miami-Dade"
    ],
    "jurisdiction": "county",
    "county_fips": "12086"
   }
  ],
  "topics": [
   "environment",
   "education"
  ],
  "eligibility": "Community-based organizations delivering projects in the county; review current RFP.",
  "description": "Competitive funding for environmental awareness and enhancement projects.",
  "note": "Official program information/RFP archive; current application cycle not verified.",
  "opens": null,
  "deadline": null,
  "amount": null,
  "tz": null,
  "tags": [],
  "reviewed_on": "2026-12-29"
 },
 {
  "id": "fl-broward-cultural",
  "state": "FL",
  "type": "County government",
  "title": "Cultural Division funding programs",
  "funder": "Broward County Cultural Division",
  "url": "https://www.broward.org/Arts?org=19",
  "kind": "directory",
  "mode": "portal",
  "areas": [
   {
    "state": "FL",
    "label": "Broward County",
    "wide": false,
    "aliases": [
     "Broward County"
    ],
    "jurisdiction": "county",
    "county_fips": "12011"
   }
  ],
  "topics": [
   "arts",
   "community development"
  ],
  "eligibility": "Arts organizations and local artists; requirements differ by grant.",
  "description": "Cultural funding and creative-sector resources.",
  "note": "Check the grants section for current program notices.",
  "opens": null,
  "deadline": null,
  "amount": null,
  "tz": null,
  "tags": [],
  "reviewed_on": "2026-12-29"
 },
 {
  "id": "fl-palm-neat",
  "state": "FL",
  "type": "County government",
  "title": "Neighborhood Engagement and Transformation (NEAT) grants",
  "funder": "Palm Beach County Office of Community Revitalization",
  "url": "https://discover.pbc.gov/ocr/pages/programs.aspx",
  "kind": "program",
  "mode": "portal",
  "areas": [
   {
    "state": "FL",
    "label": "Palm Beach County",
    "wide": false,
    "aliases": [
     "Palm Beach County"
    ],
    "jurisdiction": "county",
    "county_fips": "12099"
   }
  ],
  "topics": [
   "community development",
   "environment"
  ],
  "eligibility": "Neighborhood-based groups and organizations; designated or eligible areas and priority regions apply.",
  "description": "Resident-led neighborhood improvements; grants up to $10,000 per eligible project.",
  "note": "Check current cycle and geographic priority requirements; no open date verified.",
  "opens": null,
  "deadline": null,
  "amount": 10000,
  "tz": null,
  "tags": [],
  "reviewed_on": "2026-12-29"
 },
 {
  "id": "ca-la-ogp",
  "state": "CA",
  "type": "County government",
  "title": "Organizational Grant Program",
  "funder": "LA County Department of Arts and Culture",
  "url": "https://www.lacountyarts.org/funding/organizational-grant-program",
  "kind": "program",
  "mode": "portal",
  "areas": [
   {
    "state": "CA",
    "label": "Los Angeles County",
    "wide": false,
    "aliases": [
     "Los Angeles County"
    ],
    "jurisdiction": "county",
    "county_fips": "06037"
   }
  ],
  "topics": [
   "arts",
   "community development"
  ],
  "eligibility": "Eligible nonprofit arts organizations in Los Angeles County; check specific criteria.",
  "description": "Two-year assistance for arts organizations and public cultural services.",
  "note": "Review the current cycle and guidelines before applying.",
  "opens": null,
  "deadline": null,
  "amount": null,
  "tz": null,
  "tags": [
   "nonprofit"
  ],
  "reviewed_on": "2026-12-29"
 },
 {
  "id": "il-cook-community",
  "state": "IL",
  "type": "County government",
  "title": "Community Development Division programs",
  "funder": "Cook County Department of Planning and Development",
  "url": "https://www.cookcountyil.gov/service/community-development-division",
  "kind": "directory",
  "mode": "portal",
  "areas": [
   {
    "state": "IL",
    "label": "Cook County",
    "wide": false,
    "aliases": [
     "Cook County"
    ],
    "jurisdiction": "county",
    "county_fips": "17031"
   }
  ],
  "topics": [
   "housing",
   "community development",
   "workforce"
  ],
  "eligibility": "Applicant and service-area rules vary by CDBG/ESG and other programs.",
  "description": "Community development and homelessness-related funding programs.",
  "note": "Check the current solicitation; city and suburban coverage can differ.",
  "opens": null,
  "deadline": null,
  "amount": null,
  "tz": null,
  "tags": [],
  "reviewed_on": "2026-12-29"
 },
 {
  "id": "wa-king-unincorporated",
  "state": "WA",
  "type": "County government",
  "title": "Community grants in unincorporated King County",
  "funder": "King County Local Services",
  "url": "https://kingcounty.gov/en/dept/local-services/governance-leadership/local-government-for-unincorporated-king-county/grants-in-unincorporated-king-county",
  "kind": "directory",
  "mode": "portal",
  "areas": [
   {
    "state": "WA",
    "label": "Unincorporated King County",
    "wide": false,
    "aliases": [
     "Unincorporated King County"
    ],
    "jurisdiction": "county",
    "county_fips": "53033"
   }
  ],
  "topics": [
   "community development",
   "environment"
  ],
  "eligibility": "Projects must meet program-specific requirements and benefit unincorporated King County; incorporated cities may not qualify.",
  "description": "Community grant programs and information for the county's unincorporated areas.",
  "note": "Research source; verify exact service geography before applying.",
  "opens": null,
  "deadline": null,
  "amount": null,
  "tz": null,
  "tags": [],
  "reviewed_on": "2026-12-29"
 },
 {
  "id": "fl-miami-hcd",
  "state": "FL",
  "type": "Municipal government",
  "title": "Housing and Community Development solicitations",
  "funder": "City of Miami Department of Housing and Community Development",
  "url": "https://www.miami.gov/My-Government/Departments/Housing-Community-Development/Housing-Community-Development-RFPs-RFQs",
  "kind": "directory",
  "mode": "portal",
  "areas": [
   {
    "state": "FL",
    "label": "City of Miami",
    "wide": false,
    "aliases": [
     "City of Miami",
     "Miami"
    ],
    "jurisdiction": "municipal",
    "city": "Miami"
   }
  ],
  "topics": [
   "housing",
   "community development",
   "health"
  ],
  "eligibility": "Applicant type and service area depend on each solicitation.",
  "description": "Official housing and community development funding/solicitation listings.",
  "note": "Not an open grant; review RFPs, addenda, and deadlines on the city website.",
  "opens": null,
  "deadline": null,
  "amount": null,
  "tz": null,
  "tags": [],
  "reviewed_on": "2026-12-29"
 },
 {
  "id": "fl-miami-beach-cac-fy28",
  "state": "FL",
  "type": "Municipal government",
  "title": "FY2028 Cultural Arts Council — intent to apply",
  "funder": "City of Miami Beach Department of Tourism and Culture",
  "url": "https://www.miamibeachfl.gov/city-hall/tourism-culture/grants-and-sponsorships/miami-beach-cultural-arts-grant-program/",
  "kind": "opportunity",
  "mode": "window",
  "areas": [
   {
    "state": "FL",
    "label": "Miami Beach",
    "wide": false,
    "aliases": [
     "Miami Beach"
    ],
    "jurisdiction": "municipal",
    "city": "Miami Beach"
   }
  ],
  "topics": [
   "arts",
   "community development"
  ],
  "eligibility": "Cultural anchors and presenters meeting program guidelines; confirm venue, entity and cycle requirements.",
  "description": "City cultural programming grants with required initial intent-to-apply stage.",
  "note": "Intent opens Jan 4, 2027 at 8:30 a.m. and closes Jan 18 at 5 p.m. EST. Full application deadline is Feb 12, 2027.",
  "opens": "2027-01-04",
  "deadline": "2027-01-18",
  "amount": null,
  "tz": "America/New_York",
  "tags": [],
  "reviewed_on": "2026-12-29"
 },
 {
  "id": "ca-la-city-dca",
  "state": "CA",
  "type": "Municipal government",
  "title": "Cultural Affairs grants",
  "funder": "City of Los Angeles Department of Cultural Affairs",
  "url": "https://culture.lacity.gov/grants",
  "kind": "directory",
  "mode": "portal",
  "areas": [
   {
    "state": "CA",
    "label": "City of Los Angeles",
    "wide": false,
    "aliases": [
     "City of Los Angeles",
     "Los Angeles"
    ],
    "jurisdiction": "municipal",
    "city": "Los Angeles"
   }
  ],
  "topics": [
   "arts",
   "community development"
  ],
  "eligibility": "Artists, eligible nonprofit arts organizations and cultural producers; criteria vary by program.",
  "description": "Official city cultural grant programs.",
  "note": "Check each program's application requirements and current windows.",
  "opens": null,
  "deadline": null,
  "amount": null,
  "tz": null,
  "tags": [],
  "reviewed_on": "2026-12-29"
 },
 {
  "id": "ny-nyc-nonprofit-funding",
  "state": "NY",
  "type": "Municipal government",
  "title": "Apply for nonprofit funding",
  "funder": "City of New York",
  "url": "https://www.nyc.gov/site/nonprofits/resources/apply-for-funding.page",
  "kind": "directory",
  "mode": "portal",
  "areas": [
   {
    "state": "NY",
    "label": "New York City",
    "wide": false,
    "aliases": [
     "New York City",
     "NYC",
     "New York"
    ],
    "jurisdiction": "municipal",
    "city": "New York"
   }
  ],
  "topics": [
   "education",
   "health",
   "housing",
   "environment",
   "community development",
   "arts",
   "workforce",
   "research",
   "food security",
   "youth and families"
  ],
  "eligibility": "Prequalification and funding program eligibility may vary.",
  "description": "Official city guidance for nonprofits seeking public funding and capital support.",
  "note": "Funding directory, not an open award.",
  "opens": null,
  "deadline": null,
  "amount": null,
  "tz": null,
  "tags": [
   "nonprofit"
  ],
  "reviewed_on": "2026-12-29"
 },
 {
  "id": "il-chicago-community",
  "state": "IL",
  "type": "Municipal government",
  "title": "City of Chicago grants and community development",
  "funder": "City of Chicago",
  "url": "https://chicago.gov/content/city/en/progs/grants.html",
  "kind": "directory",
  "mode": "portal",
  "areas": [
   {
    "state": "IL",
    "label": "Chicago",
    "wide": false,
    "aliases": [
     "Chicago"
    ],
    "jurisdiction": "municipal",
    "city": "Chicago"
   }
  ],
  "topics": [
   "housing",
   "community development",
   "workforce"
  ],
  "eligibility": "Program-specific applicant and neighborhood eligibility requirements apply.",
  "description": "City grants supporting affordable housing, economic opportunity and community services.",
  "note": "Check the current grant announcement before applying.",
  "opens": null,
  "deadline": null,
  "amount": null,
  "tz": null,
  "tags": [],
  "reviewed_on": "2026-12-29"
 },
 {
  "id": "wa-seattle-tmf-2027",
  "state": "WA",
  "type": "Municipal government",
  "title": "2027 Technology Matching Fund",
  "funder": "City of Seattle Information Technology",
  "url": "https://www.seattle.gov/tech/grant-opportunities/technology-matching-fund-grants",
  "kind": "opportunity",
  "mode": "deadline",
  "areas": [
   {
    "state": "WA",
    "label": "Seattle",
    "wide": false,
    "aliases": [
     "Seattle"
    ],
    "jurisdiction": "municipal",
    "city": "Seattle"
   }
  ],
  "topics": [
   "education",
   "community development",
   "workforce"
  ],
  "eligibility": "Nonprofit organizations and community groups pursuing digital equity; matching and other requirements apply.",
  "description": "Support for digital navigation, access and digital-literacy projects.",
  "note": "City funding listing identifies Jan 15, 2027 deadline. Up to $45,000 in matching grants; verify the current guidelines and time.",
  "opens": null,
  "deadline": "2027-01-15",
  "amount": 45000,
  "tz": null,
  "tags": [
   "nonprofit",
   "other"
  ],
  "reviewed_on": "2026-12-29"
 },
 {
  "id": "wa-seattle-school-2027",
  "state": "WA",
  "type": "Municipal government",
  "title": "2027–29 K–12 School-Based Investments RFP",
  "funder": "Seattle Department of Education and Early Learning",
  "url": "https://www.seattle.gov/education/for-providers/funding-opportunities/k-12-school-based-investments-rfp",
  "kind": "opportunity",
  "mode": "deadline",
  "areas": [
   {
    "state": "WA",
    "label": "Seattle",
    "wide": false,
    "aliases": [
     "Seattle"
    ],
    "jurisdiction": "municipal",
    "city": "Seattle"
   }
  ],
  "topics": [
   "education",
   "youth and families",
   "workforce"
  ],
  "eligibility": "Seattle public and charter schools; insurance, licensing and other requirements apply.",
  "description": "Funding for academic success and college/career pathways over two school years.",
  "note": "Proposals due Jan 29, 2027 at 11:59 p.m.; verify the source time zone and RFP.",
  "opens": null,
  "deadline": "2027-01-29",
  "amount": null,
  "tz": null,
  "tags": [
   "education"
  ],
  "reviewed_on": "2026-12-29"
 },
 {
  "id": "ma-boston-public-culture-2027",
  "state": "MA",
  "type": "Municipal government",
  "title": "FY2027 Public Culture Prototype Fund — organizational projects",
  "funder": "Boston Mayor's Office of Arts and Culture",
  "url": "https://www.boston.gov/sites/default/files/file/2026/12/Public%20Culture%20Prototype%20Fund%20FY27_%20Guidelines.pdf",
  "kind": "opportunity",
  "mode": "window",
  "areas": [
   {
    "state": "MA",
    "label": "Boston",
    "wide": false,
    "aliases": [
     "Boston"
    ],
    "jurisdiction": "municipal",
    "city": "Boston"
   }
  ],
  "topics": [
   "arts",
   "community development",
   "education"
  ],
  "eligibility": "501(c)(3) nonprofit or fiscally sponsored organization based in Boston or delivering at least half its programming there; cross-sector partner required.",
  "description": "Organizational arts and culture projects supporting Boston residents.",
  "note": "Applications Nov 30, 2026–Jan 11, 2027 at 5 p.m.; organizational award $25,000 subject to a 50% annual-budget cap.",
  "opens": "2026-11-30",
  "deadline": "2027-01-11",
  "amount": 25000,
  "tz": null,
  "tags": [
   "nonprofit"
  ],
  "reviewed_on": "2026-12-29"
 },
 {
  "id": "co-denver-hfdk-2027",
  "state": "CO",
  "type": "Municipal government",
  "title": "Healthy Food for Denver's Kids — 2027 eligibility and LOI",
  "funder": "Denver Department of Public Health and Environment",
  "url": "https://denvergov.org/Government/Agencies-Departments-Offices/Agencies-Departments-Offices-Directory/Public-Health-Environment/Community-Behavioral-Health/Food-System-Programs-and-Policies/Healthy-Food-for-Denvers-Kids/Healthy-Food-for-Denvers-Kids-Grant-Opportunities",
  "kind": "opportunity",
  "mode": "window",
  "areas": [
   {
    "state": "CO",
    "label": "City and County of Denver",
    "wide": false,
    "aliases": [
     "City and County of Denver",
     "Denver"
    ],
    "jurisdiction": "municipal",
    "city": "Denver"
   }
  ],
  "topics": [
   "food security",
   "health",
   "education",
   "youth and families"
  ],
  "eligibility": "Submit eligibility form and receive eligibility notice before LOI; review RFP requirements for organizations serving Denver youth/families.",
  "description": "Food access, food education and participation in nutrition assistance programs, with certain infrastructure costs.",
  "note": "Eligibility form and LOI deadline Jan 8, 2027. Full RFP in February is invitation-only.",
  "opens": "2026-11-23",
  "deadline": "2027-01-08",
  "amount": null,
  "tz": null,
  "tags": [],
  "reviewed_on": "2026-12-29"
 },
 {
  "id": "co-denver-green-workforce-2027",
  "state": "CO",
  "type": "Municipal government",
  "title": "Green Workforce Mini Grant",
  "funder": "Denver Office of Climate Action, Sustainability and Resiliency",
  "url": "https://denvergov.org/Government/Agencies-Departments-Offices/Agencies-Departments-Offices-Directory/Climate-Action-Sustainability-and-Resiliency/Climate-Investment/Capacity/Green-Workforce",
  "kind": "opportunity",
  "mode": "deadline",
  "areas": [
   {
    "state": "CO",
    "label": "City and County of Denver",
    "wide": false,
    "aliases": [
     "City and County of Denver",
     "Denver"
    ],
    "jurisdiction": "municipal",
    "city": "Denver"
   }
  ],
  "topics": [
   "environment",
   "workforce",
   "education"
  ],
  "eligibility": "Organizations expanding or enhancing Denver green workforce training; confirm full restrictions.",
  "description": "Training and credentials for green careers with emphasis on underserved workers.",
  "note": "The city lists Jan 1, 2027 closing date and awards up to $50,000.",
  "opens": null,
  "deadline": "2027-01-01",
  "amount": 50000,
  "tz": null,
  "tags": [],
  "reviewed_on": "2026-12-29"
 },
 {
  "id": "tx-austin-arts-nexus-2027",
  "state": "TX",
  "type": "Municipal government",
  "title": "Nexus cultural funding — next announced cycle",
  "funder": "City of Austin Arts, Culture, Music and Entertainment",
  "url": "https://www.austintexas.gov/arts-culture/funding-programs",
  "kind": "program",
  "mode": "upcoming",
  "areas": [
   {
    "state": "TX",
    "label": "Austin",
    "wide": false,
    "aliases": [
     "Austin"
    ],
    "jurisdiction": "municipal",
    "city": "Austin"
   }
  ],
  "topics": [
   "arts",
   "community development"
  ],
  "eligibility": "Emerging cultural and creative individuals and organizations; verify specific project and applicant rules.",
  "description": "Funding for public creative and cultural projects in Austin.",
  "note": "City lists March 2027 opening; precise dates and amounts not published in the reviewed listing.",
  "opens": null,
  "deadline": null,
  "amount": null,
  "tz": null,
  "tags": [
   "nonprofit",
   "individual",
   "other"
  ],
  "reviewed_on": "2026-12-29"
 }
]
$seed$::jsonb;
 s record;
 oid uuid;
 v_hash text;
BEGIN
 PERFORM pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('grantlattice-government-funding-20261229000200',0));
 ALTER TABLE grantlattice.local_funding_catalog DROP CONSTRAINT IF EXISTS local_funding_catalog_funder_type_check;
 ALTER TABLE grantlattice.local_funding_catalog ADD CONSTRAINT local_funding_catalog_funder_type_check CHECK(funder_type IN ('Family foundation','Private philanthropy','Community foundation / donor funds','State government','County government','Municipal government'));
 ALTER TABLE grantlattice.local_funding_catalog ADD COLUMN IF NOT EXISTS entry_kind text NOT NULL DEFAULT 'program' CHECK(entry_kind IN ('program','directory','opportunity'));
 ALTER TABLE grantlattice.local_funding_catalog ADD COLUMN IF NOT EXISTS applicant_tags text[] NOT NULL DEFAULT '{}' CHECK(applicant_tags <@ ARRAY['nonprofit','government','education','business','individual','other']::text[]);
 ALTER TABLE grantlattice.local_funding_catalog DROP CONSTRAINT IF EXISTS local_directory_not_actionable;
 ALTER TABLE grantlattice.local_funding_catalog ADD CONSTRAINT local_directory_not_actionable CHECK(entry_kind<>'directory' OR access_mode='portal');

 -- Seed from an in-memory recordset. No table or state needs to survive a statement boundary.
 FOR s IN SELECT * FROM jsonb_to_recordset(seed) AS x(id text,state text,type text,title text,funder text,url text,kind text,mode text,areas jsonb,topics text[],eligibility text,description text,note text,opens date,deadline date,amount numeric,tz text,tags text[],reviewed_on date)
 LOOP
  IF s.url!~'^https://' OR s.reviewed_on<>DATE '2026-12-29' OR NOT grantlattice.irs_valid_filter(s.state,'','',0) OR s.state='' OR NOT EXISTS(SELECT 1 FROM jsonb_array_elements(s.areas) a WHERE a->>'state'=s.state)
   OR (s.kind='directory' AND s.mode<>'portal') OR (s.mode='window' AND (s.opens IS NULL OR s.deadline IS NULL OR s.opens>s.deadline)) OR (s.mode='deadline' AND s.deadline IS NULL)
   OR EXISTS(SELECT 1 FROM jsonb_array_elements(s.areas) a WHERE a->>'jurisdiction'='county' AND NOT EXISTS(SELECT 1 FROM grantlattice.irs_counties c WHERE c.state=s.state AND c.fips=a->>'county_fips'))
  THEN RAISE EXCEPTION 'Government seed validation failed for % (check county reference)',s.id USING ERRCODE='22023'; END IF;

  SELECT o.id INTO oid FROM grantlattice.opportunities o WHERE o.source_id='local-government' AND o.external_id=s.id;
  IF NOT FOUND THEN
   INSERT INTO grantlattice.opportunities(source_id,external_id,source_kind,source_url,title,funder,sector,geography,amount,currency,deadline,source_timezone,applicant_type,description,status,retrieved_at)
   VALUES ('local-government',s.id,'official',s.url,s.title,s.funder,array_to_string(s.topics,', '),(SELECT string_agg(a->>'label','; ') FROM jsonb_array_elements(s.areas)a),s.amount,CASE WHEN s.amount IS NOT NULL THEN 'USD' END,s.deadline,s.tz,s.eligibility,s.description,s.mode,now())
   RETURNING id INTO oid;
  END IF;

  INSERT INTO grantlattice.local_funding_catalog(opportunity_id,funder_type,access_mode,areas,topics,eligibility,window_note,opens_on,reviewed_on,entry_kind,applicant_tags)
  VALUES (oid,s.type,s.mode,s.areas,s.topics,s.eligibility,s.note,s.opens,s.reviewed_on,s.kind,s.tags)
  ON CONFLICT(opportunity_id) DO NOTHING;

  v_hash:=encode(extensions.digest(convert_to(to_jsonb(s)::text,'UTF8'),'sha256'),'hex');
  INSERT INTO grantlattice.opportunity_versions(opportunity_id,version_hash,retrieved_at,source_url,snapshot_json)
  SELECT oid,v_hash,now(),s.url,to_jsonb(s)
  WHERE NOT EXISTS(SELECT 1 FROM grantlattice.opportunity_versions v WHERE v.opportunity_id=oid AND v.version_hash=v_hash);
 END LOOP;

 IF (SELECT count(*) FROM grantlattice.opportunities o JOIN grantlattice.local_funding_catalog l ON l.opportunity_id=o.id WHERE o.source_id='local-government' AND o.external_id IN (SELECT x->>'id' FROM jsonb_array_elements(seed) x))<>jsonb_array_length(seed)
 THEN RAISE EXCEPTION 'Official government seed is incomplete'; END IF;
-- Census intersections are discovery signals, not geographic or legal eligibility determinations.
-- Existing philanthropic records lack a jurisdiction field and retain their original alias semantics.
CREATE OR REPLACE FUNCTION grantlattice.multi_local_match(s jsonb,a jsonb) RETURNS boolean
LANGUAGE sql STABLE SET search_path='' AS $$
 SELECT s->>'state'=a->>'state' AND (
 s->>'kind'='state' OR coalesce((a->>'wide')::boolean,false) OR
 CASE a->>'jurisdiction'
 WHEN 'county' THEN
  (s->>'kind'='county' AND s->>'value'=a->>'county_fips') OR
  (s->>'kind'='city' AND EXISTS(SELECT 1 FROM grantlattice.irs_place_counties p WHERE p.state=s->>'state' AND p.fips=a->>'county_fips' AND p.city_key=grantlattice.irs_city_key(s->>'value')))
 WHEN 'municipal' THEN
  (s->>'kind'='city' AND EXISTS(SELECT 1 FROM jsonb_array_elements_text(a->'aliases') b WHERE grantlattice.irs_city_key(b)=grantlattice.irs_city_key(s->>'value'))) OR
  (s->>'kind'='county' AND EXISTS(SELECT 1 FROM grantlattice.irs_place_counties p WHERE p.state=s->>'state' AND p.fips=s->>'value' AND p.city_key=grantlattice.irs_city_key(a->>'city')))
 ELSE EXISTS(SELECT 1 FROM (SELECT a->>'label' AS alias UNION ALL SELECT jsonb_array_elements_text(a->'aliases')) b
   WHERE grantlattice.local_normalize(b.alias)=grantlattice.local_normalize(CASE WHEN s->>'kind'='county' THEN (SELECT name FROM grantlattice.irs_counties WHERE state=s->>'state' AND fips=s->>'value') ELSE s->>'value' END))
 END)
$$;

-- Non-sensitive readiness/coverage and cron execution state, without inbox or tenant details.
CREATE OR REPLACE FUNCTION public.gl_funding_intelligence_status() RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 WITH gov AS (
 SELECT l.*,o.deadline,grantlattice.local_status(l.access_mode,l.opens_on,o.deadline,l.reviewed_on,current_date) AS computed_status
 FROM grantlattice.local_funding_catalog l JOIN grantlattice.opportunities o ON o.id=l.opportunity_id WHERE o.source_id='local-government'
 ), job AS (SELECT jobid,active,schedule FROM cron.job WHERE jobname='grantlattice-staging-multilocation-alerts' ORDER BY jobid DESC LIMIT 1)
 SELECT jsonb_build_object('status','ok','version','20261229000200',
 'records',(SELECT count(*) FROM gov),'states',(SELECT count(DISTINCT a->>'state') FROM gov g CROSS JOIN LATERAL jsonb_array_elements(g.areas) a),
 'state_programs',(SELECT count(*) FROM gov WHERE funder_type='State government'),
 'county_programs',(SELECT count(*) FROM gov WHERE funder_type='County government'),
 'municipal_programs',(SELECT count(*) FROM gov WHERE funder_type='Municipal government'),
 'directories',(SELECT count(*) FROM gov WHERE entry_kind='directory'),
 'published_cycles',(SELECT count(*) FROM gov WHERE entry_kind='opportunity'),
 'actionable_or_upcoming',(SELECT count(*) FROM gov WHERE computed_status IN ('open','rolling','inquiry','upcoming')),
 'review_due',(SELECT count(*) FROM gov WHERE reviewed_on<current_date-90),
 'alert_scheduler',jsonb_build_object('active',coalesce((SELECT active FROM job),false),'schedule',(SELECT schedule FROM job),
 'last_run',(SELECT r.start_time FROM cron.job_run_details r JOIN job j ON j.jobid=r.jobid ORDER BY r.runid DESC LIMIT 1),
 'last_status',(SELECT r.status FROM cron.job_run_details r JOIN job j ON j.jobid=r.jobid ORDER BY r.runid DESC LIMIT 1),
 'last_success',(SELECT r.end_time FROM cron.job_run_details r JOIN job j ON j.jobid=r.jobid WHERE r.status='succeeded' ORDER BY r.runid DESC LIMIT 1)))
$$;
CREATE OR REPLACE FUNCTION public.gl_local_funding_status() RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT jsonb_build_object('status','ok','version','20261228000600','catalog_count',(SELECT count(*) FROM grantlattice.local_funding_catalog l JOIN grantlattice.opportunities o ON o.id=l.opportunity_id WHERE o.source_id='local-philanthropy'),'coverage_states',(SELECT count(DISTINCT a->>'state') FROM grantlattice.local_funding_catalog l JOIN grantlattice.opportunities o ON o.id=l.opportunity_id CROSS JOIN LATERAL jsonb_array_elements(l.areas) a WHERE o.source_id='local-philanthropy'))
$$;
CREATE OR REPLACE FUNCTION grantlattice.local_lookup(p_state text,p_place text,p_topic text,p_type text,p_status text) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
DECLARE results jsonb; n integer; coverage integer;
BEGIN
 PERFORM grantlattice.workspace_actor();
 IF p_state IS NULL OR p_state NOT IN ('','AL','AK','AZ','AR','CA','CO','CT','DE','FL','GA','HI','ID','IL','IN','IA','KS','KY','LA','ME','MD','MA','MI','MN','MS','MO','MT','NE','NV','NH','NJ','NM','NY','NC','ND','OH','OK','OR','PA','RI','SC','SD','TN','TX','UT','VT','VA','WA','WV','WI','WY','DC') OR
 p_place IS NULL OR length(p_place)>80 OR p_place~'[[:cntrl:]]' OR (p_place<>'' AND grantlattice.local_normalize(p_place)='') OR
 p_topic IS NULL OR p_topic NOT IN ('','education','health','housing','environment','community development','arts','workforce','research','food security','youth and families') OR
 p_type IS NULL OR p_type NOT IN ('','Family foundation','Private philanthropy','Community foundation / donor funds') OR
 p_status IS NULL OR p_status NOT IN ('','actionable','upcoming','research') THEN RAISE EXCEPTION 'Invalid catalog filters' USING ERRCODE='22023'; END IF;
 SELECT count(*) INTO n FROM grantlattice.local_funding_catalog l JOIN grantlattice.opportunities o ON o.id=l.opportunity_id WHERE o.source_id='local-philanthropy';
 SELECT count(DISTINCT a->>'state') INTO coverage FROM grantlattice.local_funding_catalog l JOIN grantlattice.opportunities o ON o.id=l.opportunity_id CROSS JOIN LATERAL jsonb_array_elements(l.areas) a WHERE o.source_id='local-philanthropy';
 SELECT COALESCE(jsonb_agg(to_jsonb(q) ORDER BY q.priority,q.deadline NULLS LAST,q.funder,q.title),'[]') INTO results FROM (
 SELECT u.*,CASE WHEN u.status IN ('open','rolling','inquiry') THEN 0 WHEN u.status='upcoming' THEN 1 ELSE 2 END priority FROM (
 SELECT o.id,o.source_id,o.external_id,o.source_kind,o.source_url,o.title,o.funder,o.sector,o.geography,o.amount,o.currency,o.deadline,o.applicant_type,o.description,
 l.funder_type,l.areas,l.topics,l.eligibility,l.window_note,l.opens_on,l.reviewed_on,
 grantlattice.local_status(l.access_mode,l.opens_on,o.deadline,l.reviewed_on,current_date) status
 FROM grantlattice.local_funding_catalog l JOIN grantlattice.opportunities o ON o.id=l.opportunity_id
 WHERE o.source_id='local-philanthropy' AND (p_topic='' OR p_topic=ANY(l.topics)) AND (p_type='' OR p_type=l.funder_type)
 AND EXISTS(SELECT 1 FROM jsonb_array_elements(l.areas) a WHERE (p_state='' OR a->>'state'=p_state)
 AND (p_place='' OR (p_state<>'' AND (a->>'wide')::boolean) OR EXISTS(SELECT 1 FROM jsonb_array_elements_text(a->'aliases') b WHERE grantlattice.local_normalize(b)=grantlattice.local_normalize(p_place))))
 ) u WHERE p_status='' OR (p_status='actionable' AND u.status IN ('open','rolling','inquiry')) OR (p_status='upcoming' AND u.status='upcoming') OR (p_status='research' AND u.status IN ('portal','invitation','closed','verify'))
 ORDER BY priority,u.deadline NULLS LAST,u.funder,u.title LIMIT 100) q;
 RETURN jsonb_build_object('catalog_count',n,'coverage_states',coverage,'records',results);
END $$;

CREATE OR REPLACE FUNCTION grantlattice.save_local_grant(p_tenant uuid,p_opportunity uuid) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE a grantlattice.users; g uuid; created boolean;
BEGIN
 a:=grantlattice.require_member(p_tenant,ARRAY['owner','manager']);
 IF NOT EXISTS(SELECT 1 FROM grantlattice.local_funding_catalog l JOIN grantlattice.opportunities o ON o.id=l.opportunity_id WHERE l.opportunity_id=p_opportunity AND o.source_id IN ('local-philanthropy','local-government') AND o.source_kind='official') THEN RAISE EXCEPTION 'Catalog record unavailable' USING ERRCODE='42501'; END IF;
 INSERT INTO grantlattice.grants(tenant_id,opportunity_id,stage) VALUES(p_tenant,p_opportunity,'Evaluating') ON CONFLICT DO NOTHING RETURNING id INTO g;
 created:=g IS NOT NULL;
 IF created THEN INSERT INTO grantlattice.audit_events(tenant_id,actor_id,action,resource_id) VALUES(p_tenant,a.id,'grant.local.saved',g);
 ELSE SELECT id INTO g FROM grantlattice.grants WHERE tenant_id=p_tenant AND opportunity_id=p_opportunity; END IF;
 RETURN jsonb_build_object('id',g,'created',created);
END $$;

CREATE OR REPLACE FUNCTION public.gl_multi_catalog_search(p_scopes jsonb,p_topic text,p_min numeric,p_status text,p_offset integer,p_source text,p_level text,p_applicant text) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
DECLARE scopes jsonb;n integer;r jsonb;
BEGIN
 PERFORM grantlattice.workspace_actor();
 scopes:=grantlattice.multi_scopes(p_scopes);
 IF NOT grantlattice.irs_valid_filter('','',p_topic,p_min) OR p_status IS NULL OR p_status NOT IN ('','actionable','upcoming','research') OR p_offset IS NULL OR p_offset NOT BETWEEN 0 AND 5000
 OR p_source IS NULL OR p_source NOT IN ('local','government','all') OR p_level IS NULL OR p_level NOT IN ('','State government','County government','Municipal government') OR (p_source<>'government' AND p_level<>'')
 OR p_applicant IS NULL OR p_applicant NOT IN ('','nonprofit','government','education','business','individual','other') THEN RAISE EXCEPTION 'Invalid funding filters' USING ERRCODE='22023'; END IF;
 WITH eligible AS (
 SELECT o.id,o.source_id,o.source_url,o.title,o.funder,o.geography,o.amount,o.currency,o.deadline,o.source_timezone,o.description,o.sector,o.applicant_type,l.eligibility,l.funder_type,l.window_note,l.opens_on,l.reviewed_on,l.entry_kind,l.applicant_tags,
 grantlattice.local_status(l.access_mode,l.opens_on,o.deadline,l.reviewed_on,current_date) status,
 (SELECT jsonb_agg(s ORDER BY ord) FROM jsonb_array_elements(scopes) WITH ORDINALITY AS x(s,ord)
  WHERE EXISTS(SELECT 1 FROM jsonb_array_elements(l.areas) a WHERE grantlattice.multi_local_match(s,a))) AS matched_locations
 FROM grantlattice.local_funding_catalog l JOIN grantlattice.opportunities o ON o.id=l.opportunity_id
 WHERE (p_source='all' AND o.source_id IN ('local-philanthropy','local-government') OR p_source='government' AND o.source_id='local-government' OR p_source='local' AND o.source_id='local-philanthropy')
 AND (p_level='' OR p_level=l.funder_type) AND (p_topic='' OR p_topic=ANY(l.topics)) AND (p_min=0 OR o.amount>=p_min)
 AND (p_applicant='' OR cardinality(l.applicant_tags)=0 OR p_applicant=ANY(l.applicant_tags))
 ), matched AS (
 SELECT *,CASE WHEN status IN ('open','rolling','inquiry') THEN 0 WHEN status='upcoming' THEN 1 ELSE 2 END priority
 FROM eligible WHERE matched_locations IS NOT NULL AND (p_status='' OR (p_status='actionable' AND status IN ('open','rolling','inquiry')) OR (p_status='upcoming' AND status='upcoming') OR (p_status='research' AND status IN ('portal','invitation','closed','verify')))
 ), page AS (SELECT * FROM matched ORDER BY priority,deadline NULLS LAST,funder,title,id LIMIT 30 OFFSET p_offset)
 SELECT (SELECT count(*) FROM matched),coalesce((SELECT jsonb_agg(to_jsonb(page) ORDER BY priority,deadline NULLS LAST,funder,title,id) FROM page),'[]'::jsonb) INTO n,r;
 RETURN jsonb_build_object('total',n,'offset',p_offset,'records',r,'status',public.gl_funding_intelligence_status());
END $$;
CREATE OR REPLACE FUNCTION public.gl_multi_local_search(p_scopes jsonb,p_topic text,p_min numeric,p_status text,p_offset integer) RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT public.gl_multi_catalog_search(p_scopes,p_topic,p_min,p_status,p_offset,'local','','')||jsonb_build_object('status',public.gl_local_funding_status())
$$;
CREATE OR REPLACE FUNCTION grantlattice.multi_generate_alerts() RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE ids uuid[];n integer; l_count integer;
BEGIN
 SELECT array_agg(id) INTO ids FROM (
 SELECT id FROM grantlattice.funding_watch_profiles WHERE enabled AND
 (last_checked IS NULL OR last_checked<=now()-CASE WHEN cadence='weekly' THEN interval '6 days 23 hours' ELSE interval '23 hours' END)
 ORDER BY id FOR UPDATE SKIP LOCKED) due;
 IF ids IS NULL THEN RETURN jsonb_build_object('profiles_checked',0,'historical_alerts',0,'local_alerts',0); END IF;
 INSERT INTO grantlattice.irs_alerts(tenant_id,filing_id,match_count,match_amount)
 SELECT t.tenant_id,a.filing_id,count(*)::integer,sum(a.amount)
 FROM (SELECT DISTINCT tenant_id FROM grantlattice.funding_watch_profiles WHERE id=ANY(ids)) t
 CROSS JOIN grantlattice.irs_awards a JOIN grantlattice.irs_current_filings f ON f.id=a.filing_id
 WHERE EXISTS(SELECT 1 FROM grantlattice.funding_watch_profiles w WHERE w.id=ANY(ids) AND w.tenant_id=t.tenant_id
 AND f.imported_at>=w.changed_at AND (w.topic='' OR a.topic=w.topic) AND a.amount>=w.min_amount
 AND EXISTS(SELECT 1 FROM jsonb_array_elements(w.scopes) s WHERE grantlattice.multi_history_match(s,a.state,a.city)))
 GROUP BY t.tenant_id,a.filing_id ON CONFLICT DO NOTHING;
 GET DIAGNOSTICS n=ROW_COUNT;
 INSERT INTO grantlattice.funding_alerts(tenant_id,opportunity_id,kind,message,dedupe_key)
 SELECT t.tenant_id,o.id,CASE WHEN o.source_id='local-government' THEN 'Government funding match' ELSE 'Local funding match' END,'Reviewed funding lead matching your funding watch: '||o.title||' — '||o.funder||'. Confirm application access and eligibility.',
 'local-watch:'||o.id::text||':'||l.reviewed_on::text||':'||grantlattice.local_status(l.access_mode,l.opens_on,o.deadline,l.reviewed_on,current_date)
 FROM (SELECT DISTINCT tenant_id FROM grantlattice.funding_watch_profiles WHERE id=ANY(ids)) t
 CROSS JOIN grantlattice.local_funding_catalog l JOIN grantlattice.opportunities o ON o.id=l.opportunity_id
 WHERE grantlattice.local_status(l.access_mode,l.opens_on,o.deadline,l.reviewed_on,current_date) IN ('open','rolling','inquiry','upcoming')
 AND EXISTS(SELECT 1 FROM grantlattice.funding_watch_profiles w WHERE w.id=ANY(ids) AND w.tenant_id=t.tenant_id AND (w.topic='' OR w.topic=ANY(l.topics)) AND (w.min_amount=0 OR o.amount>=w.min_amount)
 AND EXISTS(SELECT 1 FROM jsonb_array_elements(w.scopes) s WHERE EXISTS(SELECT 1 FROM jsonb_array_elements(l.areas) a WHERE grantlattice.multi_local_match(s,a))))
 ON CONFLICT DO NOTHING;
 GET DIAGNOSTICS l_count=ROW_COUNT;
 UPDATE grantlattice.funding_watch_profiles SET last_checked=now() WHERE id=ANY(ids);
 RETURN jsonb_build_object('profiles_checked',cardinality(ids),'historical_alerts',n,'local_alerts',l_count);
END $$;

-- Preserve the original daily deadline and legacy watch scheduler; add government deadline matches to it.
CREATE OR REPLACE FUNCTION grantlattice.irs_generate_alerts() RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE n integer;d integer;l_count integer;
BEGIN
 INSERT INTO grantlattice.irs_alerts(tenant_id,filing_id,match_count,match_amount)
 SELECT w.tenant_id,f.id,count(*)::integer,sum(a.amount) FROM grantlattice.irs_watch w JOIN grantlattice.irs_current_filings f ON f.imported_at>=w.changed_at JOIN grantlattice.irs_awards a ON a.filing_id=f.id
 WHERE w.enabled AND (w.state='' OR a.state=w.state) AND (w.city='' OR lower(a.city)=lower(w.city)) AND (w.topic='' OR a.topic=w.topic) AND a.amount>=w.min_amount GROUP BY w.tenant_id,f.id ON CONFLICT DO NOTHING;
 GET DIAGNOSTICS n=ROW_COUNT;
 INSERT INTO grantlattice.funding_alerts(tenant_id,opportunity_id,kind,message,dedupe_key)
 SELECT g.tenant_id,o.id,'Deadline approaching','Source-listed deadline within 14 days: '||o.title||' ('||o.deadline::text||'). Confirm current status and closing time.','deadline:'||o.id::text||':'||o.deadline::text
 FROM grantlattice.grants g JOIN grantlattice.opportunities o ON o.id=g.opportunity_id LEFT JOIN grantlattice.local_funding_catalog l ON l.opportunity_id=o.id
 WHERE g.stage IN ('Evaluating','Pursuing','Drafting') AND o.deadline BETWEEN current_date AND current_date+14 AND ( (o.source_id='grants.gov' AND o.status='posted') OR (o.source_id IN ('local-philanthropy','local-government') AND grantlattice.local_status(l.access_mode,l.opens_on,o.deadline,l.reviewed_on,current_date)='open')) ON CONFLICT DO NOTHING;
 GET DIAGNOSTICS d=ROW_COUNT;
 INSERT INTO grantlattice.funding_alerts(tenant_id,opportunity_id,kind,message,dedupe_key)
 SELECT w.tenant_id,o.id,CASE WHEN o.source_id='local-government' THEN 'Government funding match' ELSE 'Local funding match' END,'Reviewed local lead matching your funding watch: '||o.title||' — '||o.funder||'. Confirm application access and eligibility.','local-watch:'||o.id::text||':'||l.reviewed_on::text||':'||grantlattice.local_status(l.access_mode,l.opens_on,o.deadline,l.reviewed_on,current_date)
 FROM grantlattice.irs_watch w CROSS JOIN grantlattice.local_funding_catalog l JOIN grantlattice.opportunities o ON o.id=l.opportunity_id
 WHERE w.enabled AND (w.topic='' OR w.topic=ANY(l.topics)) AND (w.min_amount=0 OR o.amount>=w.min_amount)
 AND grantlattice.local_status(l.access_mode,l.opens_on,o.deadline,l.reviewed_on,current_date) IN ('open','rolling','inquiry','upcoming')
 AND EXISTS(SELECT 1 FROM jsonb_array_elements(l.areas) a WHERE (w.state='' OR a->>'state'=w.state) AND (w.city='' OR (w.state<>'' AND (a->>'wide')::boolean) OR EXISTS(SELECT 1 FROM jsonb_array_elements_text(a->'aliases') alias WHERE grantlattice.local_normalize(alias)=grantlattice.local_normalize(w.city)))) ON CONFLICT DO NOTHING;
 GET DIAGNOSTICS l_count=ROW_COUNT;
 UPDATE grantlattice.irs_alert_run SET last_run=now(),history_alerts=n,deadline_alerts=d,local_alerts=l_count WHERE id;
 RETURN jsonb_build_object('historical_alerts',n,'deadline_alerts',d,'local_alerts',l_count);
END $$;
REVOKE ALL ON FUNCTION grantlattice.irs_generate_alerts() FROM PUBLIC,anon,authenticated,service_role;
REVOKE ALL ON FUNCTION public.gl_funding_intelligence_status(),public.gl_multi_catalog_search(jsonb,text,numeric,text,integer,text,text,text) FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION public.gl_funding_intelligence_status() TO anon,authenticated;
GRANT EXECUTE ON FUNCTION public.gl_multi_catalog_search(jsonb,text,numeric,text,integer,text,text,text) TO authenticated;
NOTIFY pgrst,'reload schema';
END;
$government_migration$;
