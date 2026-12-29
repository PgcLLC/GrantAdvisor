-- Ephemeral PostgreSQL only; assert actual seed counts and dynamically dated alert fixture.
DO $$DECLARE r jsonb;BEGIN
 r:=public.gl_funding_intelligence_status();
 IF r->>'records'<>'30' OR r->>'states'<>'9' OR r->>'state_programs'<>'11' OR r->>'county_programs'<>'8' OR r->>'municipal_programs'<>'11' OR r#>>'{alert_scheduler,last_status}'<>'succeeded' THEN RAISE EXCEPTION 'Incorrect source/scheduler coverage: %',r;END IF;
 IF (SELECT count(*) FROM grantlattice.opportunity_versions)<>30 THEN RAISE EXCEPTION 'Source provenance missing';END IF;
 IF public.gl_local_funding_status()->>'catalog_count'<>'1' THEN RAISE EXCEPTION 'Private catalog incorrectly expanded';END IF;
END $$;
-- Keep alert tests deterministic regardless of CI calendar: modify one ephemeral reviewed record.
UPDATE grantlattice.local_funding_catalog l SET opens_on=current_date-1,reviewed_on=current_date,access_mode='window' FROM grantlattice.opportunities o WHERE o.id=l.opportunity_id AND o.external_id='fl-miami-beach-cac-fy28';
UPDATE grantlattice.opportunities SET deadline=current_date+7 WHERE external_id='fl-miami-beach-cac-fy28';
UPDATE grantlattice.funding_watch_profiles SET enabled=false;
SET ROLE authenticated;
SELECT set_config('fixture.actor','f1000000-0000-4000-8000-000000000001',false);
DO $$DECLARE r jsonb;scope jsonb:='[{"state":"FL","kind":"city","value":"Miami Beach"},{"state":"FL","kind":"county","value":"12086"},{"state":"FL","kind":"state","value":""}]';BEGIN
 r:=public.gl_multi_catalog_search(scope,'arts',0,'actionable',0,'government','Municipal government','nonprofit');
 IF NOT EXISTS(SELECT 1 FROM jsonb_array_elements(r->'records') q WHERE q->>'title' LIKE 'FY2028 Cultural Arts%' AND jsonb_array_length(q->'matched_locations')=3) THEN RAISE EXCEPTION 'County/city overlap or prospecting filter: %',r;END IF;
 r:=public.gl_multi_catalog_search('[{"state":"FL","kind":"city","value":"Miami"}]','','0','research',0,'government','County government','');
 IF NOT EXISTS(SELECT 1 FROM jsonb_array_elements(r->'records') q WHERE q->>'source_id'='local-government') THEN RAISE EXCEPTION 'County research not matched to a city';END IF;
 r:=public.gl_multi_catalog_search('[{"state":"WA","kind":"city","value":"Seattle"}]','education',0,'',0,'government','Municipal government','nonprofit');
 IF EXISTS(SELECT 1 FROM jsonb_array_elements(r->'records') q WHERE q->>'title' LIKE '2027–29 K–12%') THEN RAISE EXCEPTION 'Applicant filter incorrectly includes education-only opportunity';END IF;
 r:=public.gl_multi_catalog_search(scope,'',0,'actionable',0,'all','','');
 IF EXISTS(SELECT 1 FROM jsonb_array_elements(r->'records') q WHERE q->>'entry_kind'='directory') THEN RAISE EXCEPTION 'Directory marked actionable';END IF;
 PERFORM public.gl_multi_watch_save('f0000000-0000-4000-8000-000000000001',NULL,0,'Government QA',scope,'arts',0,'daily',true);
END $$;
RESET ROLE;
INSERT INTO grantlattice.grants(tenant_id,opportunity_id,stage) SELECT 'f0000000-0000-4000-8000-000000000001',id,'Evaluating' FROM grantlattice.opportunities WHERE external_id='fl-miami-beach-cac-fy28';
DO $$DECLARE r jsonb;BEGIN
 r:=grantlattice.multi_generate_alerts();
 IF r->>'profiles_checked'<>'1' OR NOT EXISTS(SELECT 1 FROM grantlattice.funding_alerts a JOIN grantlattice.opportunities o ON o.id=a.opportunity_id WHERE a.kind='Government funding match' AND o.external_id='fl-miami-beach-cac-fy28') THEN RAISE EXCEPTION 'Government match did not alert: %',r;END IF;
 IF EXISTS(SELECT 1 FROM grantlattice.funding_alerts a JOIN grantlattice.local_funding_catalog l ON l.opportunity_id=a.opportunity_id WHERE l.entry_kind='directory') THEN RAISE EXCEPTION 'Directory emitted alert';END IF;
 UPDATE grantlattice.funding_watch_profiles SET last_checked=now()-interval '25 hours' WHERE enabled;
 r:=grantlattice.multi_generate_alerts();IF r->>'local_alerts'<>'0' THEN RAISE EXCEPTION 'Duplicate government alerts: %',r;END IF;
 r:=grantlattice.irs_generate_alerts();IF r->>'deadline_alerts'<>'1' THEN RAISE EXCEPTION 'Government saved grant missing deadline alert: %',r;END IF;
 r:=grantlattice.irs_generate_alerts();IF r->>'deadline_alerts'<>'0' THEN RAISE EXCEPTION 'Duplicate deadline alert: %',r;END IF;
END $$;
SET ROLE anon;
DO $$BEGIN
 PERFORM public.gl_funding_intelligence_status();
 BEGIN PERFORM public.gl_multi_catalog_search('[{"state":"FL","kind":"state","value":""}]','',0,'',0,'government','','');RAISE EXCEPTION 'Anonymous search allowed';EXCEPTION WHEN insufficient_privilege THEN NULL;END;
END $$;
RESET ROLE;
SELECT 'PASS: official source provenance, geography, applicant filters, alert deduplication, due deadlines and access controls' AS result;
