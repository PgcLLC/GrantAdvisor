-- Transaction-only synthetic isolation tests. No external Storage objects are created.
BEGIN;
INSERT INTO auth.users(id,aud,role,email,email_confirmed_at,created_at,updated_at) VALUES
 ('d4000000-0000-4000-8000-000000000001','authenticated','authenticated','gl-pipeline-owner@fixture.invalid',now(),now(),now()),
 ('d4000000-0000-4000-8000-000000000002','authenticated','authenticated','gl-pipeline-other@fixture.invalid',now(),now(),now()),
 ('d4000000-0000-4000-8000-000000000003','authenticated','authenticated','gl-pipeline-viewer@fixture.invalid',now(),now(),now());
INSERT INTO grantlattice.users(id,auth_user_id,email,name) VALUES
 ('a4000000-0000-4000-8000-000000000001','d4000000-0000-4000-8000-000000000001','gl-pipeline-owner@fixture.invalid','Fixture owner'),
 ('a4000000-0000-4000-8000-000000000002','d4000000-0000-4000-8000-000000000002','gl-pipeline-other@fixture.invalid','Fixture other'),
 ('a4000000-0000-4000-8000-000000000003','d4000000-0000-4000-8000-000000000003','gl-pipeline-viewer@fixture.invalid','Fixture viewer');
INSERT INTO grantlattice.tenants(id,name,legal_type,geography,mission) VALUES
 ('b4000000-0000-4000-8000-000000000001','Fixture A','Nonprofit','US','Education'),
 ('b4000000-0000-4000-8000-000000000002','Fixture B','Nonprofit','US','Housing');
INSERT INTO grantlattice.memberships(tenant_id,user_id,role) VALUES
 ('b4000000-0000-4000-8000-000000000001','a4000000-0000-4000-8000-000000000001','owner'),
 ('b4000000-0000-4000-8000-000000000002','a4000000-0000-4000-8000-000000000002','owner'),
 ('b4000000-0000-4000-8000-000000000001','a4000000-0000-4000-8000-000000000003','viewer');
-- Fixture signatures generated inside PostgreSQL; never output the key or signatures.
DO $$ DECLARE s bytea; p text; BEGIN
 SELECT secret INTO s FROM grantlattice.runtime_secrets WHERE name='staging-v1';
 p:=jsonb_build_object('action','grant.save','actor','a4000000-0000-4000-8000-000000000001','tenant','b4000000-0000-4000-8000-000000000001','issued',extract(epoch FROM now()),'refresh',false,'topic','education','record',jsonb_build_object('id','999999999999999','title','Synthetic fixture only','funder','Fixture','deadline','2027-01-31','status','posted','sector','Education','description','Education'))::text;
 PERFORM set_config('gl_test.grant_payload',p,true); PERFORM set_config('gl_test.grant_mac',encode(extensions.hmac(convert_to(p,'UTF8'),s,'sha256'),'hex'),true);
 p:=jsonb_build_object('action','document.reserve','actor','a4000000-0000-4000-8000-000000000001','tenant','b4000000-0000-4000-8000-000000000001','issued',extract(epoch FROM now()),'document','c4000000-0000-4000-8000-000000000001','version','c4000000-0000-4000-8000-000000000002','filename','fixture.txt','category','Other','mime','text/plain','bytes',12,'sha256',repeat('a',64))::text;
 PERFORM set_config('gl_test.doc_payload',p,true); PERFORM set_config('gl_test.doc_mac',encode(extensions.hmac(convert_to(p,'UTF8'),s,'sha256'),'hex'),true);
 p:=jsonb_build_object('action','document.finalize','actor','a4000000-0000-4000-8000-000000000001','tenant','b4000000-0000-4000-8000-000000000001','issued',extract(epoch FROM now()),'version','c4000000-0000-4000-8000-000000000002')::text;
 PERFORM set_config('gl_test.final_payload',p,true); PERFORM set_config('gl_test.final_mac',encode(extensions.hmac(convert_to(p,'UTF8'),s,'sha256'),'hex'),true);
END $$;
SET LOCAL ROLE authenticated;
DO $$ BEGIN
 PERFORM set_config('request.jwt.claims','{"sub":"d4000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
END $$;
DO $$ DECLARE t uuid:='b4000000-0000-4000-8000-000000000001'; g uuid; v uuid:='c4000000-0000-4000-8000-000000000002'; path text:=t||'/'||v||'.enc'; BEGIN
 BEGIN PERFORM public.gl_save_grant(current_setting('gl_test.grant_payload'),repeat('0',64)); RAISE EXCEPTION 'Forged source accepted'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 g:=(public.gl_save_grant(current_setting('gl_test.grant_payload'),current_setting('gl_test.grant_mac'))->>'id')::uuid;
 IF public.gl_save_grant(current_setting('gl_test.grant_payload'),current_setting('gl_test.grant_mac'))->>'created'<>'false' THEN RAISE EXCEPTION 'Duplicate saved grant'; END IF;
 PERFORM set_config('gl_test.gid',g::text,true);
 IF jsonb_array_length(public.gl_pipeline(t)->'grants')<>1 THEN RAISE EXCEPTION 'Pipeline save failed'; END IF;
 BEGIN PERFORM public.gl_transition_grant(t,g,1,'Submitted'); RAISE EXCEPTION 'Approval bypass'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 PERFORM public.gl_transition_grant(t,g,1,'Pursuing');
 BEGIN PERFORM public.gl_transition_grant(t,g,1,'Drafting'); RAISE EXCEPTION 'Stale revision accepted'; EXCEPTION WHEN unique_violation THEN NULL; END;
 PERFORM public.gl_reserve_document(current_setting('gl_test.doc_payload'),current_setting('gl_test.doc_mac'));
 IF NOT grantlattice.storage_allowed(path,true) OR grantlattice.storage_allowed(path,false) OR grantlattice.storage_allowed(t||'/unknown.enc',true) THEN RAISE EXCEPTION 'Reservation authorization failed'; END IF;
 BEGIN PERFORM public.gl_finalize_document(current_setting('gl_test.final_payload'),current_setting('gl_test.final_mac')); RAISE EXCEPTION 'Finalized missing object'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 BEGIN PERFORM public.gl_preview_document(t,v); RAISE EXCEPTION 'Pending preview allowed'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 BEGIN PERFORM secret FROM grantlattice.runtime_secrets; RAISE EXCEPTION 'Runtime key readable'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
END $$;
DO $$ DECLARE t uuid:='b4000000-0000-4000-8000-000000000001'; v uuid:='c4000000-0000-4000-8000-000000000002'; BEGIN
 PERFORM set_config('request.jwt.claims','{"sub":"d4000000-0000-4000-8000-000000000002","role":"authenticated"}',true);
 BEGIN PERFORM public.gl_pipeline(t); RAISE EXCEPTION 'Cross tenant read'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 BEGIN PERFORM public.gl_save_grant(current_setting('gl_test.grant_payload'),current_setting('gl_test.grant_mac')); RAISE EXCEPTION 'Cross actor signature accepted'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 IF grantlattice.storage_allowed(t||'/'||v||'.enc',true) OR grantlattice.storage_allowed(t||'/'||v||'.enc',false) THEN RAISE EXCEPTION 'Cross tenant storage'; END IF;
 PERFORM set_config('request.jwt.claims','{"sub":"d4000000-0000-4000-8000-000000000003","role":"authenticated"}',true);
 IF jsonb_array_length(public.gl_pipeline(t)->'documents')<>0 THEN RAISE EXCEPTION 'Viewer saw document metadata'; END IF;
 BEGIN PERFORM public.gl_transition_grant(t,current_setting('gl_test.gid')::uuid,2,'Drafting'); RAISE EXCEPTION 'Viewer updated grant'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 IF grantlattice.storage_allowed(t||'/'||v||'.enc',true) THEN RAISE EXCEPTION 'Viewer uploaded'; END IF;
END $$;
RESET ROLE;
ROLLBACK;
SELECT 'PASS: source attestation, pipeline idempotence, stage gates, tenant and Storage authorization; fixtures rolled back' AS result;
