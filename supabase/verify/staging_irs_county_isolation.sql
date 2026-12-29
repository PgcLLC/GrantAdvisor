-- Run after the 2020 Census reference loader has finished. Rollback all fixtures.
BEGIN;
DO $$BEGIN
 IF public.gl_irs_county_status()->>'status'<>'ok' OR (public.gl_irs_county_status()->>'jurisdictions')::integer<>51 THEN RAISE EXCEPTION 'National reference not ready'; END IF;
END $$;
INSERT INTO auth.users(id,aud,role,email,email_confirmed_at,created_at,updated_at) VALUES
 ('d8000000-0000-4000-8000-000000000001','authenticated','authenticated','gl-county-owner@fixture.invalid',now(),now(),now());
INSERT INTO grantlattice.users(id,auth_user_id,email,name) VALUES
 ('a8000000-0000-4000-8000-000000000001','d8000000-0000-4000-8000-000000000001','gl-county-owner@fixture.invalid','County fixture owner');
INSERT INTO grantlattice.tenants(id,name,legal_type,geography,mission) VALUES ('b8000000-0000-4000-8000-000000000001','County fixture','Nonprofit','Florida','Education');
INSERT INTO grantlattice.memberships(tenant_id,user_id,role) VALUES ('b8000000-0000-4000-8000-000000000001','a8000000-0000-4000-8000-000000000001','owner');
INSERT INTO grantlattice.irs_archives(archive) VALUES('2025_TEOS_XML_98Z.zip');
INSERT INTO grantlattice.irs_filings(id,ein,funder,tax_end,amended,archive,member,xml_hash,rows_seen,rows_excluded,truncated)
 VALUES('202599999999999998','999999998','County synthetic foundation','2025-12-31',false,'2025_TEOS_XML_98Z.zip','202599999999999998_public.xml',repeat('b',64),3,0,false);
INSERT INTO grantlattice.irs_awards(filing_id,row_number,recipient,city,state,topic,amount) VALUES
 ('202599999999999998',1,'Synthetic Miami recipient','MIAMI','FL','education',9876543210),
 ('202599999999999998',2,'Synthetic boundary recipient','Fanning Springs','FL','education',9876543210),
 ('202599999999999998',3,'Synthetic unmapped recipient','GL Fixture Unknown Place','FL','education',9876543210);
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims','{"sub":"d8000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
DO $$DECLARE r jsonb;v jsonb;c text;BEGIN
 r:=public.gl_irs_counties('FL');
 IF NOT EXISTS(SELECT 1 FROM jsonb_array_elements(r->'counties') x WHERE x->>'fips'='12086' AND x->>'name'='Miami-Dade County') THEN RAISE EXCEPTION 'County lookup failed'; END IF;
 r:=public.gl_irs_county_search('FL','12086','','education',9876543210,0);
 SELECT x INTO v FROM jsonb_array_elements(r->'records') x WHERE x->>'ein'='999999998';
 IF v IS NULL OR (v->>'match_count')::int<>1 OR (v->>'ambiguous_count')::int<>0 THEN RAISE EXCEPTION 'Single county match failed'; END IF;
 FOREACH c IN ARRAY ARRAY['12041','12075'] LOOP
  r:=public.gl_irs_county_search('FL',c,'Fanning Springs','education',9876543210,0);
  SELECT x INTO v FROM jsonb_array_elements(r->'records') x WHERE x->>'ein'='999999998';
  IF v IS NULL OR (v->>'match_count')::int<>1 OR (v->>'ambiguous_count')::int<>1 THEN RAISE EXCEPTION 'Multi-county match or deduplication failed'; END IF;
 END LOOP;
 BEGIN PERFORM public.gl_irs_county_search('NY','12086','','',0,0); RAISE EXCEPTION 'Cross-state county accepted'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
END $$;
RESET ROLE;
SET LOCAL ROLE anon;
DO $$BEGIN
 BEGIN PERFORM public.gl_irs_counties('FL'); RAISE EXCEPTION 'Anonymous county list allowed'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 BEGIN PERFORM public.gl_irs_county_search('FL','12086','','',0,0); RAISE EXCEPTION 'Anonymous county search allowed'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
END $$;
ROLLBACK;
SELECT 'PASS: nationwide reference, FIPS/state validation, single/multi-county historical matches, deduplication, anonymous denial' AS result;
