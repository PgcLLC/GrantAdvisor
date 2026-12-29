-- Local smoke test: exercise real migration, HMAC and city/county SQL against synthetic data.
DO $$DECLARE p text; sig text; r jsonb; source text:=repeat('a',64); kh bytea:=decode(repeat('ab',32),'hex');
BEGIN
 p:=jsonb_build_object('action','begin','issued',extract(epoch FROM now()),'county_hash',source,'place_hash',source,'counties',3143,'places',33037)::text;
 sig:=encode(extensions.hmac(convert_to(p,'UTF8'),kh,'sha256'),'hex');
 BEGIN PERFORM public.gl_irs_county_worker(p,repeat('0',64)); RAISE EXCEPTION 'Unsigned loader accepted'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 r:=public.gl_irs_county_worker(p,sig);
 IF r->>'status'<>'pending' THEN RAISE EXCEPTION 'Not gated before reference completion'; END IF;
 p:=jsonb_build_object('action','counties','issued',extract(epoch FROM now()),'county_hash',source,'place_hash',source,'rows',jsonb_build_array(jsonb_build_object('fips','12086','state','FL','name','Miami-Dade County'),jsonb_build_object('fips','12041','state','FL','name','Gilchrist County'),jsonb_build_object('fips','12075','state','FL','name','Levy County')))::text;
 sig:=encode(extensions.hmac(convert_to(p,'UTF8'),kh,'sha256'),'hex');
 r:=public.gl_irs_county_worker(p,sig);
 IF (r->>'county_rows')::int<>3 THEN RAISE EXCEPTION 'County batch failed'; END IF;
 r:=public.gl_irs_county_worker(p,sig);
 IF (r->>'county_rows')::int<>3 THEN RAISE EXCEPTION 'County replay duplicated rows'; END IF;
 p:=jsonb_build_object('action','places','issued',extract(epoch FROM now()),'county_hash',source,'place_hash',source,'rows',jsonb_build_array(jsonb_build_object('fips','12086','state','FL','city','Miami','place_id','45000'),jsonb_build_object('fips','12041','state','FL','city','Fanning Springs','place_id','21850'),jsonb_build_object('fips','12075','state','FL','city','Fanning Springs','place_id','21850')))::text;
 sig:=encode(extensions.hmac(convert_to(p,'UTF8'),kh,'sha256'),'hex');
 r:=public.gl_irs_county_worker(p,sig);
 IF (r->>'place_rows')::int<>3 THEN RAISE EXCEPTION 'Place batch failed'; END IF;
 p:=jsonb_build_object('action','finalize','issued',extract(epoch FROM now()),'county_hash',source,'place_hash',source)::text;
 sig:=encode(extensions.hmac(convert_to(p,'UTF8'),kh,'sha256'),'hex');
 BEGIN PERFORM public.gl_irs_county_worker(p,sig); RAISE EXCEPTION 'Incomplete national reference accepted'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
END $$;
-- Bypass completeness solely in this ephemeral fixture to execute search on three counties.
UPDATE grantlattice.irs_geo_reference SET ready=true WHERE id;
INSERT INTO grantlattice.irs_filings(id,ein,funder,tax_end,archive,member,rows_seen,rows_excluded,truncated) VALUES('202599999999999998','999999998','Synthetic foundation','2025-12-31','2025_TEOS_XML_98Z.zip','202599999999999998_public.xml',3,0,false);
INSERT INTO grantlattice.irs_awards VALUES ('202599999999999998',1,'Synthetic Miami recipient','MIAMI','FL','education',100),('202599999999999998',2,'Synthetic boundary recipient','Fanning Springs','FL','education',200),('202599999999999998',3,'Synthetic unmapped recipient','Unknown place','FL','education',300);
SET ROLE authenticated;
DO $$DECLARE r jsonb; c text; BEGIN
 r:=public.gl_irs_counties('FL');
 IF jsonb_array_length(r->'counties')<>3 THEN RAISE EXCEPTION 'County listing failed'; END IF;
 r:=public.gl_irs_county_search('FL','12086','','education',0,0);
 IF r#>>'{records,0,match_count}' <> '1' OR r#>>'{records,0,match_amount}' <> '100' OR r#>>'{records,0,ambiguous_count}' <> '0' THEN RAISE EXCEPTION 'Single county matching failed: %',r; END IF;
 FOREACH c IN ARRAY ARRAY['12041','12075'] LOOP
  r:=public.gl_irs_county_search('FL',c,'Fanning Springs','education',0,0);
  IF r#>>'{records,0,match_count}' <> '1' OR r#>>'{records,0,ambiguous_count}' <> '1' OR r#>>'{records,0,examples,0,candidate_count}' <> '2' THEN RAISE EXCEPTION 'Ambiguous county match failed: %',r; END IF;
 END LOOP;
 BEGIN PERFORM public.gl_irs_county_search('NY','12086','','',0,0); RAISE EXCEPTION 'Cross-state FIPS accepted'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
END $$;
RESET ROLE;
SET ROLE anon;
DO $$BEGIN
 BEGIN PERFORM public.gl_irs_counties('FL'); RAISE EXCEPTION 'Anonymous list authorized'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 BEGIN PERFORM public.gl_irs_county_search('FL','12086','','',0,0); RAISE EXCEPTION 'Anonymous search authorized'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
END $$;
RESET ROLE;
SELECT 'PASS: county migration compiled, HMAC/replay and reference gating, single/multi-county search, FIPS validation and anonymous denial' AS result;
