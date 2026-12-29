-- Synthetic transaction-local fixtures only. Always rolled back; no real accounts altered.
BEGIN;
INSERT INTO auth.users(id,aud,role,email,email_confirmed_at,created_at,updated_at) VALUES
 ('d3000000-0000-4000-8000-000000000001','authenticated','authenticated','gl-workspace-owner@fixture.invalid',now(),now(),now()),
 ('d3000000-0000-4000-8000-000000000002','authenticated','authenticated','gl-workspace-consultant@fixture.invalid',now(),now(),now()),
 ('d3000000-0000-4000-8000-000000000003','authenticated','authenticated','gl-workspace-other@fixture.invalid',now(),now(),now()),
 ('d3000000-0000-4000-8000-000000000004','authenticated','authenticated','gl-workspace-operator@fixture.invalid',now(),now(),now()),
 ('d3000000-0000-4000-8000-000000000005','authenticated','authenticated','gl-workspace-viewer@fixture.invalid',now(),now(),now());
INSERT INTO grantlattice.users(id,auth_user_id,email,name,platform_role,onboarding_allowed) VALUES
 ('a3000000-0000-4000-8000-000000000001','d3000000-0000-4000-8000-000000000001','gl-workspace-owner@fixture.invalid','Synthetic Owner',NULL,true),
 ('a3000000-0000-4000-8000-000000000002','d3000000-0000-4000-8000-000000000002','gl-workspace-consultant@fixture.invalid','Synthetic Consultant','consultant',false),
 ('a3000000-0000-4000-8000-000000000003','d3000000-0000-4000-8000-000000000003','gl-workspace-other@fixture.invalid','Synthetic Other',NULL,false),
 ('a3000000-0000-4000-8000-000000000004','d3000000-0000-4000-8000-000000000004','gl-workspace-operator@fixture.invalid','Synthetic Operator','operator',false),
 ('a3000000-0000-4000-8000-000000000005','d3000000-0000-4000-8000-000000000005','gl-workspace-viewer@fixture.invalid','Synthetic Viewer',NULL,false);
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims','{"sub":"d3000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
DO $$ DECLARE t uuid; c uuid; x jsonb; BEGIN
 IF public.gl_workspace_snapshot(NULL)->>'kind'<>'onboarding' THEN RAISE EXCEPTION 'Onboarding view failed'; END IF;
 t:=(public.gl_create_workspace('Synthetic Workspace','Nonprofit','US','Test mission')->>'id')::uuid;
 PERFORM set_config('gl_test.tenant',t::text,true);
 x:=public.gl_workspace_snapshot(t); IF x->>'kind'<>'customer' OR x->>'role'<>'owner' THEN RAISE EXCEPTION 'Owner assignment failed'; END IF;
 BEGIN PERFORM public.gl_create_workspace('Duplicate','Nonprofit','US','Test mission'); RAISE EXCEPTION 'Duplicate onboarding allowed'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 BEGIN PERFORM public.gl_request_consulting(t,'a3000000-0000-4000-8000-000000000002','Proposal review',false); RAISE EXCEPTION 'Consent bypass'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 c:=(public.gl_request_consulting(t,'a3000000-0000-4000-8000-000000000002','Proposal review',true)->>'id')::uuid;
 PERFORM set_config('gl_test.case',c::text,true);
 BEGIN PERFORM public.gl_request_consulting(t,'a3000000-0000-4000-8000-000000000002','Proposal review',true); RAISE EXCEPTION 'Duplicate request allowed'; EXCEPTION WHEN unique_violation THEN NULL; END;
END $$;
RESET ROLE;
INSERT INTO grantlattice.memberships(tenant_id,user_id,role) VALUES(current_setting('gl_test.tenant')::uuid,'a3000000-0000-4000-8000-000000000005','viewer');
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims','{"sub":"d3000000-0000-4000-8000-000000000005","role":"authenticated"}',true);
DO $$ DECLARE t uuid:=current_setting('gl_test.tenant')::uuid; BEGIN
 IF jsonb_array_length(public.gl_workspace_snapshot(t)->'cases')<>0 THEN RAISE EXCEPTION 'Viewer saw consulting requests'; END IF;
 BEGIN PERFORM public.gl_request_consulting(t,'a3000000-0000-4000-8000-000000000002','Proposal review',true); RAISE EXCEPTION 'Viewer wrote request'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
END $$;
SELECT set_config('request.jwt.claims','{"sub":"d3000000-0000-4000-8000-000000000003","role":"authenticated"}',true);
DO $$ BEGIN
 BEGIN PERFORM public.gl_workspace_snapshot(current_setting('gl_test.tenant')::uuid); RAISE EXCEPTION 'Cross-tenant read allowed'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 BEGIN PERFORM public.gl_transition_consulting(current_setting('gl_test.case')::uuid,1,'Cancelled'); RAISE EXCEPTION 'Cross-tenant cancel allowed'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
END $$;
SELECT set_config('request.jwt.claims','{"sub":"d3000000-0000-4000-8000-000000000002","role":"authenticated"}',true);
DO $$ DECLARE c uuid:=current_setting('gl_test.case')::uuid; x jsonb; BEGIN
 x:=public.gl_workspace_snapshot(NULL); IF x->>'kind'<>'consultant' OR jsonb_array_length(x->'cases')<>1 OR x#>>'{cases,0,id}'<>c::text THEN RAISE EXCEPTION 'Consultant assignment failed'; END IF;
 IF x::text LIKE '%sealed_%' OR x::text LIKE '%Test mission%' THEN RAISE EXCEPTION 'Protected content leaked'; END IF;
 BEGIN PERFORM public.gl_workspace_snapshot(current_setting('gl_test.tenant')::uuid); RAISE EXCEPTION 'Consultant tenant access allowed'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 BEGIN PERFORM public.gl_transition_consulting(c,1,'Qualified'); RAISE EXCEPTION 'Skipped triage allowed'; EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 PERFORM public.gl_transition_consulting(c,1,'Triaged');
 BEGIN PERFORM public.gl_transition_consulting(c,1,'Qualified'); RAISE EXCEPTION 'Stale revision allowed'; EXCEPTION WHEN unique_violation THEN NULL; END;
 PERFORM public.gl_transition_consulting(c,2,'Qualified');
END $$;
SELECT set_config('request.jwt.claims','{"sub":"d3000000-0000-4000-8000-000000000004","role":"authenticated"}',true);
DO $$ BEGIN
 IF public.gl_workspace_snapshot(NULL)->>'kind'<>'operator' THEN RAISE EXCEPTION 'Operator view failed'; END IF;
 BEGIN PERFORM public.gl_workspace_snapshot(current_setting('gl_test.tenant')::uuid); RAISE EXCEPTION 'Operator tenant access allowed'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 BEGIN PERFORM public.gl_transition_consulting(current_setting('gl_test.case')::uuid,3,'Declined'); RAISE EXCEPTION 'Operator mutated request'; EXCEPTION WHEN insufficient_privilege THEN NULL; END;
END $$;
SELECT set_config('request.jwt.claims','{"sub":"d3000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
DO $$ BEGIN
 PERFORM public.gl_transition_consulting(current_setting('gl_test.case')::uuid,3,'Cancelled');
 IF public.gl_workspace_snapshot(current_setting('gl_test.tenant')::uuid)#>>'{cases,0,status}'<>'Cancelled' THEN RAISE EXCEPTION 'Cancellation failed'; END IF;
END $$;
RESET ROLE;
DO $$ BEGIN
 IF (SELECT count(*) FROM grantlattice.audit_events WHERE resource_id=current_setting('gl_test.case')::uuid)<>4 THEN RAISE EXCEPTION 'Missing intake audit events'; END IF;
 IF EXISTS(SELECT 1 FROM grantlattice.engagement_access_grants WHERE tenant_id=current_setting('gl_test.tenant')::uuid) OR EXISTS(SELECT 1 FROM grantlattice.consulting_document_scopes WHERE tenant_id=current_setting('gl_test.tenant')::uuid) THEN RAISE EXCEPTION 'Intake created unauthorized scope'; END IF;
 IF has_function_privilege('anon','public.gl_workspace_snapshot(uuid)','EXECUTE') OR has_table_privilege('authenticated','grantlattice.consulting_cases','SELECT') THEN RAISE EXCEPTION 'Unintended grants'; END IF;
END $$;
ROLLBACK;
SELECT 'workspace authorization, structured intake, triage, cancellation and audit verified; fixtures rolled back' AS result;
