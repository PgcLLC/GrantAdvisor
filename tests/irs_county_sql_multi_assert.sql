-- Execute only after county smoke and multi-location migration in ephemeral PostgreSQL.
SET ROLE authenticated;
SELECT set_config('fixture.actor','f1000000-0000-4000-8000-000000000001',false);
DO $$DECLARE r jsonb;scopes jsonb:='[{"state":"FL","kind":"city","value":"Miami"},{"state":"FL","kind":"county","value":"12086"},{"state":"CA","kind":"state","value":""}]';profile uuid;
BEGIN
 r:=public.gl_multi_local_search(scopes,'education',0,'',0);
 IF (r->>'total')::int<>1 OR jsonb_array_length(r#>'{records,0,matched_locations}')<>3 THEN RAISE EXCEPTION 'Local overlap or matched-location labels wrong: %',r;END IF;
 r:=public.gl_multi_history_search(scopes,'education',0,0);
 IF (r->>'total')::int<>1 OR (r#>>'{records,0,match_count}')::int<>1 OR (r#>>'{records,0,match_amount}')::numeric<>100 THEN RAISE EXCEPTION 'Duplicate historical rows: %',r;END IF;
 BEGIN PERFORM public.gl_multi_history_search('[{"state":"NY","kind":"county","value":"12086"}]','','0',0);RAISE EXCEPTION 'Cross-state county authorized';EXCEPTION WHEN invalid_parameter_value THEN NULL;END;
 r:=public.gl_multi_watch_save('f0000000-0000-4000-8000-000000000001',NULL,0,'Daily portfolio',scopes,'education',0,'daily',true);profile:=(r->>'id')::uuid;
 PERFORM public.gl_multi_watch_save('f0000000-0000-4000-8000-000000000001',NULL,0,'Weekly portfolio',scopes,'education',0,'weekly',true);
 r:=public.gl_multi_watch_list('f0000000-0000-4000-8000-000000000001');
 IF jsonb_array_length(r->'profiles')<>2 THEN RAISE EXCEPTION 'Profiles not saved';END IF;
 BEGIN PERFORM public.gl_multi_watch_save('f0000000-0000-4000-8000-000000000001',profile,0,'Stale update',scopes,'education',0,'daily',true);RAISE EXCEPTION 'Stale revision accepted';EXCEPTION WHEN unique_violation THEN NULL;END;
 BEGIN PERFORM public.gl_multi_watch_list('f0000000-0000-4000-8000-000000000002');RAISE EXCEPTION 'Cross-tenant profile list';EXCEPTION WHEN insufficient_privilege THEN NULL;END;
 PERFORM set_config('fixture.actor','f1000000-0000-4000-8000-000000000002',false);
 PERFORM public.gl_multi_watch_list('f0000000-0000-4000-8000-000000000001');
 BEGIN PERFORM public.gl_multi_watch_delete('f0000000-0000-4000-8000-000000000001',profile,1);RAISE EXCEPTION 'Viewer deletion';EXCEPTION WHEN insufficient_privilege THEN NULL;END;
 BEGIN PERFORM grantlattice.multi_generate_alerts();RAISE EXCEPTION 'Client invoked job';EXCEPTION WHEN insufficient_privilege THEN NULL;END;
END $$;
RESET ROLE;
INSERT INTO grantlattice.irs_filings(id,ein,funder,tax_end,archive,member,rows_seen,rows_excluded,truncated) VALUES('202599999999999997','999999997','Synthetic multi-location foundation','2025-12-31','2025_TEOS_XML_98Z.zip','202599999999999997_public.xml',3,0,false);
INSERT INTO grantlattice.irs_awards VALUES('202599999999999997',1,'Synthetic Miami recipient','Miami','FL','education',400),('202599999999999997',2,'Synthetic California recipient','Los Angeles','CA','education',500),('202599999999999997',3,'Synthetic excluded recipient','Albany','NY','education',200);
DO $$DECLARE r jsonb;BEGIN
 r:=grantlattice.multi_generate_alerts();
 IF (r->>'profiles_checked')::int<>2 OR (r->>'historical_alerts')::int<>1 OR (r->>'local_alerts')::int<>1 THEN RAISE EXCEPTION 'Alert generation failed: %',r;END IF;
 IF (SELECT match_count FROM grantlattice.irs_alerts WHERE filing_id='202599999999999997')<>2 OR (SELECT match_amount FROM grantlattice.irs_alerts WHERE filing_id='202599999999999997')<>900 THEN RAISE EXCEPTION 'Alert totals counted overlaps';END IF;
 r:=grantlattice.multi_generate_alerts();IF (r->>'profiles_checked')::int<>0 THEN RAISE EXCEPTION 'Repeated run not throttled';END IF;
 UPDATE grantlattice.funding_watch_profiles SET last_checked=now()-interval '25 hours';
 r:=grantlattice.multi_generate_alerts();IF (r->>'profiles_checked')::int<>1 OR (r->>'historical_alerts')::int<>0 OR (r->>'local_alerts')::int<>0 THEN RAISE EXCEPTION 'Cadence or alert replay incorrect: %',r;END IF;
END $$;
SET ROLE anon;
DO $$BEGIN
 BEGIN PERFORM public.gl_multi_history_search('[{"state":"FL","kind":"city","value":"Miami"}]','',0,0);RAISE EXCEPTION 'Anonymous search allowed';EXCEPTION WHEN insufficient_privilege THEN NULL;END;
END $$;
RESET ROLE;
SELECT 'PASS: multi-location unions, county validation, watch CRUD, tenant isolation, cadence and idempotent alerts' AS result;
