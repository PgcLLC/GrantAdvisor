-- First staging business slice. No client table grants or protected payload access.
BEGIN;
ALTER TABLE grantlattice.users ADD COLUMN onboarding_allowed boolean NOT NULL DEFAULT false;

CREATE OR REPLACE FUNCTION grantlattice.session_context()
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path = '' AS $$
 SELECT pg_catalog.jsonb_build_object('auth_user_id',u.auth_user_id,'id',u.id,'name',u.name,
 'platform_role',u.platform_role,'onboarding_allowed',u.onboarding_allowed,'memberships',COALESCE((
 SELECT pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('id',t.id,'name',t.name,'role',m.role) ORDER BY t.id)
 FROM grantlattice.memberships m JOIN grantlattice.tenants t ON t.id=m.tenant_id WHERE m.user_id=u.id),'[]'::jsonb))
 FROM grantlattice.users u WHERE auth.role()='authenticated' AND auth.uid() IS NOT NULL
 AND u.auth_user_id=auth.uid() AND u.disabled_at IS NULL;
$$;

CREATE FUNCTION grantlattice.workspace_actor() RETURNS grantlattice.users
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE a grantlattice.users;
BEGIN
 SELECT u.* INTO a FROM grantlattice.users u JOIN auth.users x ON x.id=u.auth_user_id
 WHERE auth.role()='authenticated' AND u.auth_user_id=auth.uid() AND u.disabled_at IS NULL AND x.email_confirmed_at IS NOT NULL;
 IF a.id IS NULL THEN RAISE EXCEPTION 'Staging access denied' USING ERRCODE='42501'; END IF;
 RETURN a;
END $$;

CREATE FUNCTION grantlattice.workspace_snapshot(p_tenant_id uuid DEFAULT NULL) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = '' AS $$
DECLARE a grantlattice.users; r text; org jsonb; cases jsonb; grants jsonb; consultants jsonb;
BEGIN
 a:=grantlattice.workspace_actor();
 IF a.platform_role='operator' THEN
  IF p_tenant_id IS NOT NULL THEN RAISE EXCEPTION 'Tenant access denied' USING ERRCODE='42501'; END IF;
  RETURN pg_catalog.jsonb_build_object('kind','operator','metrics',pg_catalog.jsonb_build_object(
   'organizations',(SELECT count(*) FROM grantlattice.tenants),'users',(SELECT count(*) FROM grantlattice.users WHERE disabled_at IS NULL),
   'consultants',(SELECT count(*) FROM grantlattice.users WHERE platform_role='consultant' AND disabled_at IS NULL),
   'open_requests',(SELECT count(*) FROM grantlattice.consulting_cases WHERE status IN ('New','Triaged','Qualified'))));
 ELSIF a.platform_role='consultant' THEN
  IF p_tenant_id IS NOT NULL THEN RAISE EXCEPTION 'Tenant access denied' USING ERRCODE='42501'; END IF;
  SELECT COALESCE(pg_catalog.jsonb_agg(pg_catalog.to_jsonb(q) ORDER BY q.updated_at DESC),'[]'::jsonb) INTO cases FROM (
   SELECT c.id,c.revision,c.status,c.updated_at,t.name AS organization,e.service,e.sharing_confirmed_at
   FROM grantlattice.consulting_cases c JOIN grantlattice.enquiries e ON e.id=c.enquiry_id AND e.tenant_id=c.tenant_id
   JOIN grantlattice.tenants t ON t.id=c.tenant_id
   WHERE c.consultant_id=a.id AND e.consultant_id=a.id AND e.sharing_confirmed_at IS NOT NULL
   ORDER BY c.updated_at DESC LIMIT 100) q;
  RETURN pg_catalog.jsonb_build_object('kind','consultant','cases',cases);
 END IF;
 IF p_tenant_id IS NULL THEN
  IF a.onboarding_allowed AND NOT EXISTS(SELECT 1 FROM grantlattice.memberships m WHERE m.user_id=a.id) THEN
   RETURN pg_catalog.jsonb_build_object('kind','onboarding');
  END IF;
  RAISE EXCEPTION 'Workspace required' USING ERRCODE='42501';
 END IF;
 SELECT m.role INTO r FROM grantlattice.memberships m WHERE m.user_id=a.id AND m.tenant_id=p_tenant_id;
 IF r IS NULL THEN RAISE EXCEPTION 'Workspace access denied' USING ERRCODE='42501'; END IF;
 SELECT pg_catalog.jsonb_build_object('id',t.id,'name',t.name,'legal_type',t.legal_type,'geography',t.geography,'mission',t.mission,'currency',t.currency) INTO org FROM grantlattice.tenants t WHERE t.id=p_tenant_id;
 SELECT COALESCE(pg_catalog.jsonb_agg(pg_catalog.to_jsonb(q) ORDER BY q.created_at DESC),'[]'::jsonb) INTO grants FROM (
  SELECT g.id,g.stage,g.revision,g.created_at,o.title,o.funder,o.deadline,o.source_url,o.source_kind
  FROM grantlattice.grants g JOIN grantlattice.opportunities o ON o.id=g.opportunity_id WHERE g.tenant_id=p_tenant_id ORDER BY g.created_at DESC LIMIT 100) q;
 cases:='[]'::jsonb; consultants:='[]'::jsonb;
 IF r IN ('owner','manager') THEN
  SELECT COALESCE(pg_catalog.jsonb_agg(pg_catalog.to_jsonb(q) ORDER BY q.updated_at DESC),'[]'::jsonb) INTO cases FROM (
   SELECT c.id,c.status,c.revision,c.updated_at,e.service,e.sharing_confirmed_at,u.name AS consultant
   FROM grantlattice.consulting_cases c JOIN grantlattice.enquiries e ON e.id=c.enquiry_id AND e.tenant_id=c.tenant_id
   JOIN grantlattice.users u ON u.id=c.consultant_id WHERE c.tenant_id=p_tenant_id ORDER BY c.updated_at DESC LIMIT 100) q;
  SELECT COALESCE(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('id',u.id,'name',u.name) ORDER BY u.name),'[]'::jsonb) INTO consultants FROM grantlattice.users u JOIN auth.users x ON x.id=u.auth_user_id WHERE u.platform_role='consultant' AND u.disabled_at IS NULL AND x.email_confirmed_at IS NOT NULL;
 END IF;
 RETURN pg_catalog.jsonb_build_object('kind','customer','role',r,'organization',org,'grants',grants,'cases',cases,'consultants',consultants);
END $$;

CREATE FUNCTION grantlattice.create_workspace(p_name text,p_legal_type text,p_geography text,p_mission text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE a grantlattice.users; t uuid;
BEGIN
 a:=grantlattice.workspace_actor();
 -- Lock the identity to prevent two concurrent onboarding submissions.
 SELECT * INTO a FROM grantlattice.users WHERE id=a.id AND disabled_at IS NULL FOR UPDATE;
 IF a.id IS NULL OR a.platform_role IS NOT NULL OR NOT a.onboarding_allowed OR EXISTS(SELECT 1 FROM grantlattice.memberships m WHERE m.user_id=a.id) THEN RAISE EXCEPTION 'Onboarding not authorized' USING ERRCODE='42501'; END IF;
 IF p_name IS NULL OR length(btrim(p_name)) NOT BETWEEN 2 AND 120 OR p_legal_type IS NULL OR p_legal_type NOT IN ('Nonprofit','Government','Education','Business','Other') OR p_geography IS NULL OR length(btrim(p_geography)) NOT BETWEEN 2 AND 120 OR p_mission IS NULL OR length(btrim(p_mission)) NOT BETWEEN 2 AND 500 THEN RAISE EXCEPTION 'Invalid organization profile' USING ERRCODE='22023'; END IF;
 INSERT INTO grantlattice.tenants(name,legal_type,geography,mission) VALUES(btrim(p_name),p_legal_type,btrim(p_geography),btrim(p_mission)) RETURNING id INTO t;
 INSERT INTO grantlattice.memberships(tenant_id,user_id,role) VALUES(t,a.id,'owner');
 UPDATE grantlattice.users SET onboarding_allowed=false WHERE id=a.id;
 INSERT INTO grantlattice.audit_events(tenant_id,actor_id,action,resource_id) VALUES(t,a.id,'workspace.created',t);
 RETURN pg_catalog.jsonb_build_object('id',t);
END $$;

CREATE FUNCTION grantlattice.request_consulting(p_tenant_id uuid,p_consultant_id uuid,p_service text,p_consent boolean) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE a grantlattice.users; e uuid; c uuid;
BEGIN
 a:=grantlattice.workspace_actor();
 IF a.platform_role IS NOT NULL OR NOT EXISTS(SELECT 1 FROM grantlattice.memberships m WHERE m.user_id=a.id AND m.tenant_id=p_tenant_id AND m.role IN ('owner','manager')) THEN RAISE EXCEPTION 'Consulting request denied' USING ERRCODE='42501'; END IF;
 IF p_consent IS DISTINCT FROM true OR p_service IS NULL OR p_service NOT IN ('Funding strategy','Proposal review','Governance assessment','Post-award support') THEN RAISE EXCEPTION 'Choose a service and confirm consent' USING ERRCODE='22023'; END IF;
 IF NOT EXISTS(SELECT 1 FROM grantlattice.users u JOIN auth.users x ON x.id=u.auth_user_id WHERE u.id=p_consultant_id AND u.platform_role='consultant' AND u.disabled_at IS NULL AND x.email_confirmed_at IS NOT NULL) THEN RAISE EXCEPTION 'Consultant unavailable' USING ERRCODE='22023'; END IF;
 -- Serialize requests for this tenant; duplicate active service requests are rejected.
 PERFORM 1 FROM grantlattice.tenants WHERE id=p_tenant_id FOR UPDATE;
 IF EXISTS(SELECT 1 FROM grantlattice.enquiries e WHERE e.tenant_id=p_tenant_id AND e.consultant_id=p_consultant_id AND e.service=p_service AND e.status NOT IN ('Completed','Declined','Cancelled')) THEN RAISE EXCEPTION 'An active request already exists' USING ERRCODE='23505'; END IF;
 -- No message or private payload is accepted at all. The explicit sentinel denotes ABSENT content, not encryption.
 INSERT INTO grantlattice.enquiries(tenant_id,customer_id,consultant_id,service,sealed_message,status,sharing_confirmed_at)
 VALUES(p_tenant_id,a.id,p_consultant_id,p_service,'absent:structured-intake-v1','New',now()) RETURNING id INTO e;
 INSERT INTO grantlattice.consulting_cases(tenant_id,enquiry_id,consultant_id,customer_id,status,sealed_payload)
 VALUES(p_tenant_id,e,p_consultant_id,a.id,'New','absent:structured-intake-v1') RETURNING id INTO c;
 INSERT INTO grantlattice.audit_events(tenant_id,actor_id,action,resource_id) VALUES(p_tenant_id,a.id,'consulting.intake.created',c);
 RETURN pg_catalog.jsonb_build_object('id',c);
END $$;

CREATE FUNCTION grantlattice.transition_consulting(p_case_id uuid,p_revision integer,p_status text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
DECLARE a grantlattice.users; c grantlattice.consulting_cases;
BEGIN
 a:=grantlattice.workspace_actor();
 SELECT * INTO c FROM grantlattice.consulting_cases q WHERE q.id=p_case_id AND q.sealed_payload='absent:structured-intake-v1' FOR UPDATE;
 IF c.id IS NULL THEN RAISE EXCEPTION 'Request unavailable' USING ERRCODE='42501'; END IF;
 IF p_status IS NULL THEN RAISE EXCEPTION 'Invalid status' USING ERRCODE='22023'; END IF;
 IF a.platform_role='consultant' AND c.consultant_id=a.id THEN
  IF NOT ((c.status='New' AND p_status IN ('Triaged','Declined')) OR (c.status='Triaged' AND p_status IN ('Qualified','Declined')) OR (c.status='Qualified' AND p_status='Declined')) THEN RAISE EXCEPTION 'Transition not allowed' USING ERRCODE='22023'; END IF;
 ELSIF a.platform_role IS NULL AND p_status='Cancelled' AND c.status IN ('New','Triaged','Qualified') AND EXISTS(SELECT 1 FROM grantlattice.memberships m WHERE m.user_id=a.id AND m.tenant_id=c.tenant_id AND m.role IN ('owner','manager')) THEN NULL;
 ELSE RAISE EXCEPTION 'Request access denied' USING ERRCODE='42501'; END IF;
 IF p_revision IS DISTINCT FROM c.revision THEN RAISE EXCEPTION 'Request has changed; reload before updating' USING ERRCODE='23505'; END IF;
 UPDATE grantlattice.consulting_cases SET status=p_status,revision=revision+1,updated_at=now() WHERE id=c.id;
 UPDATE grantlattice.enquiries SET status=p_status WHERE id=c.enquiry_id AND tenant_id=c.tenant_id;
 INSERT INTO grantlattice.audit_events(tenant_id,actor_id,action,resource_id,metadata) VALUES(c.tenant_id,a.id,'consulting.intake.transition',c.id,pg_catalog.jsonb_build_object('from',c.status,'to',p_status,'revision',c.revision+1));
 RETURN pg_catalog.jsonb_build_object('id',c.id,'status',p_status,'revision',c.revision+1);
END $$;

CREATE FUNCTION public.gl_workspace_snapshot(p_tenant_id uuid DEFAULT NULL) RETURNS jsonb LANGUAGE sql STABLE SECURITY INVOKER SET search_path = '' AS $$ SELECT grantlattice.workspace_snapshot(p_tenant_id); $$;
CREATE FUNCTION public.gl_create_workspace(p_name text,p_legal_type text,p_geography text,p_mission text) RETURNS jsonb LANGUAGE sql SECURITY INVOKER SET search_path = '' AS $$ SELECT grantlattice.create_workspace(p_name,p_legal_type,p_geography,p_mission); $$;
CREATE FUNCTION public.gl_request_consulting(p_tenant_id uuid,p_consultant_id uuid,p_service text,p_consent boolean) RETURNS jsonb LANGUAGE sql SECURITY INVOKER SET search_path = '' AS $$ SELECT grantlattice.request_consulting(p_tenant_id,p_consultant_id,p_service,p_consent); $$;
CREATE FUNCTION public.gl_transition_consulting(p_case_id uuid,p_revision integer,p_status text) RETURNS jsonb LANGUAGE sql SECURITY INVOKER SET search_path = '' AS $$ SELECT grantlattice.transition_consulting(p_case_id,p_revision,p_status); $$;
CREATE FUNCTION public.gl_workspace_status() RETURNS jsonb LANGUAGE sql STABLE SECURITY INVOKER SET search_path = '' AS $$ SELECT pg_catalog.jsonb_build_object('status','ok','version','20261228000300'); $$;

REVOKE ALL ON FUNCTION grantlattice.workspace_actor(),grantlattice.workspace_snapshot(uuid),grantlattice.create_workspace(text,text,text,text),grantlattice.request_consulting(uuid,uuid,text,boolean),grantlattice.transition_consulting(uuid,integer,text) FROM PUBLIC,anon,authenticated,service_role;
REVOKE ALL ON FUNCTION public.gl_workspace_snapshot(uuid),public.gl_create_workspace(text,text,text,text),public.gl_request_consulting(uuid,uuid,text,boolean),public.gl_transition_consulting(uuid,integer,text),public.gl_workspace_status() FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION grantlattice.workspace_snapshot(uuid),grantlattice.create_workspace(text,text,text,text),grantlattice.request_consulting(uuid,uuid,text,boolean),grantlattice.transition_consulting(uuid,integer,text),public.gl_workspace_snapshot(uuid),public.gl_create_workspace(text,text,text,text),public.gl_request_consulting(uuid,uuid,text,boolean),public.gl_transition_consulting(uuid,integer,text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.gl_workspace_status() TO anon,authenticated;
NOTIFY pgrst,'reload schema';
COMMIT;
