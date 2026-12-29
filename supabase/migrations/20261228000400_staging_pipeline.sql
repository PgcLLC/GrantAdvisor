-- Staging pipeline and private document storage. Apply only to the designated staging project.
BEGIN;
CREATE EXTENSION IF NOT EXISTS pgcrypto WITH SCHEMA extensions;
CREATE TABLE grantlattice.runtime_secrets (
  name text PRIMARY KEY, secret bytea NOT NULL CHECK(octet_length(secret)=32)
);
ALTER TABLE grantlattice.runtime_secrets ENABLE ROW LEVEL SECURITY;
ALTER TABLE grantlattice.runtime_secrets FORCE ROW LEVEL SECURITY;
REVOKE ALL ON grantlattice.runtime_secrets FROM PUBLIC,anon,authenticated,service_role;
INSERT INTO grantlattice.runtime_secrets VALUES ('staging-v1',extensions.gen_random_bytes(32));
ALTER TABLE grantlattice.opportunities ADD COLUMN discovery_topic text;
INSERT INTO storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
VALUES ('grantlattice-staging-private','grantlattice-staging-private',false,2097180,ARRAY['application/octet-stream']);
CREATE FUNCTION grantlattice.runtime_mac(p_payload text,p_mac text) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT COALESCE(length(p_payload)<=30000 AND p_mac ~ '^[0-9a-f]{64}$' AND
  encode(extensions.hmac(convert_to(p_payload,'UTF8'),s.secret,'sha256'),'hex')=p_mac,false)
 FROM grantlattice.runtime_secrets s WHERE s.name='staging-v1';
$$;
CREATE FUNCTION grantlattice.attested(p_action text,p_payload text,p_mac text) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
DECLARE a grantlattice.users; j jsonb;
BEGIN
 a:=grantlattice.workspace_actor();
 IF NOT COALESCE(grantlattice.runtime_mac(p_payload,p_mac),false) THEN RAISE EXCEPTION 'Attestation denied' USING ERRCODE='42501'; END IF;
 j:=p_payload::jsonb;
 IF j->>'action' IS DISTINCT FROM p_action OR j->>'actor' IS DISTINCT FROM a.id::text OR
  COALESCE(abs(extract(epoch FROM now())-(j->>'issued')::numeric)>120,true) THEN RAISE EXCEPTION 'Attestation expired or invalid' USING ERRCODE='42501'; END IF;
 RETURN j;
END $$;
CREATE FUNCTION grantlattice.require_member(p_tenant uuid,p_roles text[]) RETURNS grantlattice.users
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
DECLARE a grantlattice.users;
BEGIN
 a:=grantlattice.workspace_actor();
 IF a.platform_role IS NOT NULL OR NOT EXISTS(SELECT 1 FROM grantlattice.memberships m WHERE m.user_id=a.id AND m.tenant_id=p_tenant AND m.role=ANY(p_roles)) THEN
  RAISE EXCEPTION 'Tenant access denied' USING ERRCODE='42501';
 END IF;
 RETURN a;
END $$;
CREATE FUNCTION grantlattice.pipeline(p_tenant uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
DECLARE a grantlattice.users; r text; g jsonb; d jsonb:='[]'; alerts jsonb;
BEGIN
 a:=grantlattice.require_member(p_tenant,ARRAY['owner','manager','reviewer','viewer']);
 SELECT role INTO r FROM grantlattice.memberships WHERE tenant_id=p_tenant AND user_id=a.id;
 SELECT COALESCE(jsonb_agg(to_jsonb(q) ORDER BY q.deadline NULLS LAST,q.created_at DESC),'[]') INTO g FROM (
  SELECT g.id,g.stage,g.revision,g.created_at,o.external_id,o.title,o.funder,o.deadline,o.source_url,o.source_kind,o.status,o.retrieved_at,o.discovery_topic,o.sector,o.applicant_type,o.description
  FROM grantlattice.grants g JOIN grantlattice.opportunities o ON o.id=g.opportunity_id WHERE g.tenant_id=p_tenant
  ORDER BY o.deadline NULLS LAST,g.created_at DESC LIMIT 100) q;
 IF r IN ('owner','manager','reviewer') THEN
  SELECT COALESCE(jsonb_agg(to_jsonb(q) ORDER BY q.created_at DESC),'[]') INTO d FROM (
   SELECT v.id,d.title,d.category,v.filename,v.mime,v.bytes,v.processing_status,v.reason,v.created_at
   FROM grantlattice.documents d JOIN grantlattice.document_versions v ON v.tenant_id=d.tenant_id AND v.document_id=d.id
   WHERE d.tenant_id=p_tenant AND d.deleted_at IS NULL AND v.processing_status<>'deleted' ORDER BY v.created_at DESC LIMIT 100) q;
 END IF;
 SELECT COALESCE(jsonb_agg(to_jsonb(q) ORDER BY q.created_at DESC),'[]') INTO alerts FROM (
  SELECT f.kind,f.message,f.created_at FROM grantlattice.funding_alerts f WHERE f.tenant_id=p_tenant ORDER BY f.created_at DESC LIMIT 20) q;
 RETURN jsonb_build_object('grants',g,'documents',d,'alerts',alerts);
END $$;
CREATE FUNCTION grantlattice.save_grant(p_payload text,p_mac text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE j jsonb; s jsonb; a grantlattice.users; t uuid; oid uuid; gid uuid; prev grantlattice.opportunities; h text; url text; closing date; changed boolean; newgrant boolean;
BEGIN
 j:=grantlattice.attested('grant.save',p_payload,p_mac); t:=(j->>'tenant')::uuid;
 a:=grantlattice.require_member(t,ARRAY['owner','manager']); s:=j->'record';
 IF s->>'id' IS NULL OR s->>'id' !~ '^[0-9]{1,15}$' OR COALESCE(length(s->>'title'),0) NOT BETWEEN 1 AND 600 OR
 COALESCE(length(s->>'funder'),0) NOT BETWEEN 1 AND 600 OR COALESCE(s->>'status','') NOT IN ('posted','forecasted','closed','archived') OR
 COALESCE(j->>'topic','!') NOT IN ('','education','health','housing','environment','community development','arts','workforce','research') THEN RAISE EXCEPTION 'Invalid source' USING ERRCODE='22023'; END IF;
 closing:=(s->>'deadline')::date; url:='https://www.grants.gov/search-results-detail/'||(s->>'id');
 -- Serialize official source updates even when different tenants save the same record.
 PERFORM pg_advisory_xact_lock(hashtextextended('grants.gov:'||(s->>'id'),0));
 SELECT * INTO prev FROM grantlattice.opportunities WHERE source_id='grants.gov' AND external_id=s->>'id';
 IF (j->>'refresh')::boolean IS TRUE AND (prev.id IS NULL OR NOT EXISTS(SELECT 1 FROM grantlattice.grants WHERE tenant_id=t AND opportunity_id=prev.id)) THEN RAISE EXCEPTION 'Grant not assigned' USING ERRCODE='42501'; END IF;
 IF prev.id IS NOT NULL AND COALESCE(s->>'detail_status','')<>'Retrieved' THEN
  s:=s||jsonb_build_object('sector',prev.sector,'applicant_type',prev.applicant_type,'description',prev.description);
 END IF;
 INSERT INTO grantlattice.opportunities(source_id,external_id,source_kind,source_url,title,funder,sector,applicant_type,description,deadline,status,retrieved_at,discovery_topic)
 VALUES('grants.gov',s->>'id','official',url,s->>'title',s->>'funder',s->>'sector',s->>'applicant_type',s->>'description',closing,s->>'status',now(),j->>'topic')
 ON CONFLICT(source_id,external_id) DO UPDATE SET source_url=EXCLUDED.source_url,title=EXCLUDED.title,funder=EXCLUDED.funder,sector=EXCLUDED.sector,applicant_type=EXCLUDED.applicant_type,description=EXCLUDED.description,deadline=EXCLUDED.deadline,status=EXCLUDED.status,retrieved_at=EXCLUDED.retrieved_at
 RETURNING id INTO oid;
 s:=s-'detail_status'; h:=encode(extensions.digest(convert_to(s::text,'UTF8'),'sha256'),'hex');
 INSERT INTO grantlattice.opportunity_versions(opportunity_id,version_hash,retrieved_at,source_url,snapshot_json) VALUES(oid,h,now(),url,s) ON CONFLICT DO NOTHING;
 changed:=prev.id IS NOT NULL AND (prev.deadline IS DISTINCT FROM closing OR prev.status IS DISTINCT FROM s->>'status');
 IF changed THEN
  INSERT INTO grantlattice.funding_alerts(tenant_id,opportunity_id,kind,message,dedupe_key)
  SELECT tenant_id,oid,'Source change','Closing date or status changed. Review the official opportunity.','change:'||oid||':'||h
  FROM grantlattice.grants WHERE opportunity_id=oid ON CONFLICT DO NOTHING;
 END IF;
 INSERT INTO grantlattice.grants(tenant_id,opportunity_id,stage) VALUES(t,oid,'Evaluating') ON CONFLICT DO NOTHING RETURNING id INTO gid;
 newgrant:=gid IS NOT NULL;
 IF gid IS NULL THEN SELECT id INTO gid FROM grantlattice.grants WHERE tenant_id=t AND opportunity_id=oid; END IF;
 INSERT INTO grantlattice.audit_events(tenant_id,actor_id,action,resource_id) VALUES(t,a.id,CASE WHEN newgrant THEN 'grant.saved' ELSE 'grant.source.checked' END,gid);
 RETURN jsonb_build_object('id',gid,'created',newgrant);
END $$;
CREATE FUNCTION grantlattice.transition_grant(p_tenant uuid,p_grant uuid,p_revision integer,p_stage text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE a grantlattice.users; g grantlattice.grants;
BEGIN
 a:=grantlattice.require_member(p_tenant,ARRAY['owner','manager']);
 SELECT * INTO g FROM grantlattice.grants WHERE tenant_id=p_tenant AND id=p_grant FOR UPDATE;
 IF g.id IS NULL THEN RAISE EXCEPTION 'Grant unavailable' USING ERRCODE='42501'; END IF;
 IF p_revision IS DISTINCT FROM g.revision THEN RAISE EXCEPTION 'Stale revision' USING ERRCODE='23505'; END IF;
 IF NOT COALESCE((g.stage='Evaluating' AND p_stage IN ('Pursuing','Withdrawn')) OR (g.stage='Pursuing' AND p_stage IN ('Evaluating','Drafting','Withdrawn')) OR (g.stage='Drafting' AND p_stage IN ('Pursuing','Withdrawn')) OR (g.stage='Withdrawn' AND p_stage='Evaluating'),false) THEN RAISE EXCEPTION 'Transition denied' USING ERRCODE='22023'; END IF;
 UPDATE grantlattice.grants SET stage=p_stage,revision=revision+1 WHERE id=g.id AND tenant_id=p_tenant;
 INSERT INTO grantlattice.audit_events(tenant_id,actor_id,action,resource_id,metadata) VALUES(p_tenant,a.id,'grant.transition',g.id,jsonb_build_object('from',g.stage,'to',p_stage));
 RETURN jsonb_build_object('id',g.id,'stage',p_stage,'revision',g.revision+1);
END $$;
CREATE FUNCTION grantlattice.reserve_document(p_payload text,p_mac text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE j jsonb; a grantlattice.users; t uuid; d uuid; v uuid; n bigint; f text; m text;
BEGIN
 j:=grantlattice.attested('document.reserve',p_payload,p_mac); t:=(j->>'tenant')::uuid; a:=grantlattice.require_member(t,ARRAY['owner','manager']);
 d:=(j->>'document')::uuid; v:=(j->>'version')::uuid; n:=(j->>'bytes')::bigint; f:=j->>'filename'; m:=j->>'mime';
 IF d IS NULL OR v IS NULL OR COALESCE(n,0) NOT BETWEEN 1 AND 2097152 OR COALESCE(length(f),0) NOT BETWEEN 1 AND 180 OR f ~ '[[:cntrl:]/\\]' OR
 COALESCE(m,'') NOT IN ('text/plain','application/pdf','application/vnd.openxmlformats-officedocument.wordprocessingml.document') OR
 (m='text/plain' AND n>262144) OR COALESCE(j->>'sha256','') !~ '^[0-9a-f]{64}$' OR COALESCE(j->>'category','') NOT IN ('Organization','Financial','Program','Governance','Other') THEN RAISE EXCEPTION 'Invalid document' USING ERRCODE='22023'; END IF;
 PERFORM 1 FROM grantlattice.tenants WHERE id=t FOR UPDATE;
 IF EXISTS(SELECT 1 FROM grantlattice.document_versions q WHERE q.tenant_id=t AND q.sha256=j->>'sha256' AND (q.processing_status IN ('text_validated','quarantined','clean') OR (q.processing_status='pending' AND q.created_at>now()-interval '5 minutes'))) THEN RAISE EXCEPTION 'Duplicate document' USING ERRCODE='23505'; END IF;
 INSERT INTO grantlattice.documents(id,tenant_id,title,category,created_by) VALUES(d,t,f,j->>'category',a.id);
 INSERT INTO grantlattice.document_versions(id,tenant_id,document_id,version,filename,mime,bytes,sha256,processing_status,object_key,encryption_key_ref)
 VALUES(v,t,d,1,f,m,n,j->>'sha256','pending',t||'/'||v||'.enc','staging-v1');
 RETURN jsonb_build_object('id',v);
END $$;
CREATE FUNCTION grantlattice.storage_allowed(p_name text,p_write boolean) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT EXISTS(SELECT 1 FROM grantlattice.document_versions v JOIN grantlattice.documents d ON d.tenant_id=v.tenant_id AND d.id=v.document_id
 JOIN grantlattice.memberships m ON m.tenant_id=v.tenant_id JOIN grantlattice.users u ON u.id=m.user_id JOIN auth.users x ON x.id=u.auth_user_id
 WHERE v.object_key=p_name AND v.encryption_key_ref='staging-v1' AND d.deleted_at IS NULL AND auth.role()='authenticated' AND u.auth_user_id=auth.uid() AND u.disabled_at IS NULL AND u.platform_role IS NULL AND x.email_confirmed_at IS NOT NULL
 AND ((p_write AND m.role IN ('owner','manager') AND d.created_by=u.id AND v.processing_status='pending' AND v.created_at>now()-interval '5 minutes') OR
 (NOT p_write AND m.role IN ('owner','manager','reviewer') AND v.processing_status='text_validated')));
$$;
-- Restrictive guards also prevent unrelated permissive policies from exposing this bucket.
CREATE POLICY gl_staging_insert ON storage.objects FOR INSERT TO authenticated WITH CHECK(bucket_id='grantlattice-staging-private' AND grantlattice.storage_allowed(name,true));
CREATE POLICY gl_staging_select ON storage.objects FOR SELECT TO authenticated USING(bucket_id='grantlattice-staging-private' AND grantlattice.storage_allowed(name,false));
CREATE POLICY gl_staging_insert_guard ON storage.objects AS RESTRICTIVE FOR INSERT TO anon,authenticated WITH CHECK(bucket_id<>'grantlattice-staging-private' OR grantlattice.storage_allowed(name,true));
CREATE POLICY gl_staging_select_guard ON storage.objects AS RESTRICTIVE FOR SELECT TO anon,authenticated USING(bucket_id<>'grantlattice-staging-private' OR grantlattice.storage_allowed(name,false));
CREATE POLICY gl_staging_update_guard ON storage.objects AS RESTRICTIVE FOR UPDATE TO anon,authenticated USING(bucket_id<>'grantlattice-staging-private') WITH CHECK(bucket_id<>'grantlattice-staging-private');
CREATE POLICY gl_staging_delete_guard ON storage.objects AS RESTRICTIVE FOR DELETE TO anon,authenticated USING(bucket_id<>'grantlattice-staging-private');
CREATE FUNCTION grantlattice.finalize_document(p_payload text,p_mac text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE j jsonb; a grantlattice.users; t uuid; v grantlattice.document_versions; st text;
BEGIN
 j:=grantlattice.attested('document.finalize',p_payload,p_mac); t:=(j->>'tenant')::uuid; a:=grantlattice.require_member(t,ARRAY['owner','manager']);
 SELECT q.* INTO v FROM grantlattice.document_versions q JOIN grantlattice.documents d ON d.tenant_id=q.tenant_id AND d.id=q.document_id
 WHERE q.tenant_id=t AND q.id=(j->>'version')::uuid AND q.processing_status='pending' AND q.encryption_key_ref='staging-v1' AND d.created_by=a.id AND d.deleted_at IS NULL FOR UPDATE OF q;
 IF v.id IS NULL OR NOT EXISTS(SELECT 1 FROM storage.objects o WHERE o.bucket_id='grantlattice-staging-private' AND o.name=v.object_key) THEN RAISE EXCEPTION 'Upload not completed' USING ERRCODE='22023'; END IF;
 st:=CASE WHEN v.mime='text/plain' THEN 'text_validated' ELSE 'quarantined' END;
 UPDATE grantlattice.document_versions SET processing_status=st,reason=CASE WHEN st='quarantined' THEN 'Malware screening and isolated extraction required; preview disabled.' ELSE 'UTF-8 validated; not an antivirus scan.' END WHERE id=v.id;
 INSERT INTO grantlattice.audit_events(tenant_id,actor_id,action,resource_id,metadata) VALUES(t,a.id,'document.uploaded',v.id,jsonb_build_object('status',st));
 RETURN jsonb_build_object('id',v.id,'processing_status',st);
END $$;
CREATE FUNCTION grantlattice.preview_document(p_tenant uuid,p_version uuid) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE a grantlattice.users; v grantlattice.document_versions;
BEGIN
 a:=grantlattice.require_member(p_tenant,ARRAY['owner','manager','reviewer']);
 SELECT q.* INTO v FROM grantlattice.document_versions q JOIN grantlattice.documents d ON d.tenant_id=q.tenant_id AND d.id=q.document_id
 WHERE q.tenant_id=p_tenant AND q.id=p_version AND q.processing_status='text_validated' AND q.mime='text/plain' AND q.encryption_key_ref='staging-v1' AND d.deleted_at IS NULL;
 IF v.id IS NULL THEN RAISE EXCEPTION 'Preview unavailable' USING ERRCODE='42501'; END IF;
 INSERT INTO grantlattice.audit_events(tenant_id,actor_id,action,resource_id) VALUES(p_tenant,a.id,'document.preview.requested',v.id);
 RETURN jsonb_build_object('id',v.id,'filename',v.filename,'bytes',v.bytes,'sha256',v.sha256);
END $$;
CREATE FUNCTION grantlattice.pipeline_status(p_mac text) RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT jsonb_build_object('status','ok','version','20261228000400')
 WHERE grantlattice.runtime_mac('grantlattice-health-v1',p_mac) AND EXISTS(SELECT 1 FROM storage.buckets WHERE id='grantlattice-staging-private' AND NOT public);
$$;
CREATE FUNCTION public.gl_pipeline_status(p_mac text) RETURNS jsonb LANGUAGE sql STABLE SECURITY INVOKER SET search_path='' AS $$ SELECT grantlattice.pipeline_status(p_mac); $$;
CREATE FUNCTION public.gl_pipeline(p_tenant uuid) RETURNS jsonb LANGUAGE sql STABLE SECURITY INVOKER SET search_path='' AS $$ SELECT grantlattice.pipeline(p_tenant); $$;
CREATE FUNCTION public.gl_save_grant(p_payload text,p_mac text) RETURNS jsonb LANGUAGE sql SECURITY INVOKER SET search_path='' AS $$ SELECT grantlattice.save_grant(p_payload,p_mac); $$;
CREATE FUNCTION public.gl_transition_grant(p_tenant uuid,p_grant uuid,p_revision integer,p_stage text) RETURNS jsonb LANGUAGE sql SECURITY INVOKER SET search_path='' AS $$ SELECT grantlattice.transition_grant(p_tenant,p_grant,p_revision,p_stage); $$;
CREATE FUNCTION public.gl_reserve_document(p_payload text,p_mac text) RETURNS jsonb LANGUAGE sql SECURITY INVOKER SET search_path='' AS $$ SELECT grantlattice.reserve_document(p_payload,p_mac); $$;
CREATE FUNCTION public.gl_finalize_document(p_payload text,p_mac text) RETURNS jsonb LANGUAGE sql SECURITY INVOKER SET search_path='' AS $$ SELECT grantlattice.finalize_document(p_payload,p_mac); $$;
CREATE FUNCTION public.gl_preview_document(p_tenant uuid,p_version uuid) RETURNS jsonb LANGUAGE sql SECURITY INVOKER SET search_path='' AS $$ SELECT grantlattice.preview_document(p_tenant,p_version); $$;
REVOKE ALL ON FUNCTION grantlattice.runtime_mac(text,text),grantlattice.attested(text,text,text),grantlattice.require_member(uuid,text[]),grantlattice.pipeline_status(text),grantlattice.pipeline(uuid),grantlattice.save_grant(text,text),grantlattice.transition_grant(uuid,uuid,integer,text),grantlattice.reserve_document(text,text),grantlattice.finalize_document(text,text),grantlattice.preview_document(uuid,uuid),grantlattice.storage_allowed(text,boolean),public.gl_pipeline_status(text),public.gl_pipeline(uuid),public.gl_save_grant(text,text),public.gl_transition_grant(uuid,uuid,integer,text),public.gl_reserve_document(text,text),public.gl_finalize_document(text,text),public.gl_preview_document(uuid,uuid) FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION grantlattice.pipeline_status(text),public.gl_pipeline_status(text),grantlattice.storage_allowed(text,boolean) TO anon,authenticated;
GRANT EXECUTE ON FUNCTION grantlattice.pipeline(uuid),grantlattice.save_grant(text,text),grantlattice.transition_grant(uuid,uuid,integer,text),grantlattice.reserve_document(text,text),grantlattice.finalize_document(text,text),grantlattice.preview_document(uuid,uuid),public.gl_pipeline(uuid),public.gl_save_grant(text,text),public.gl_transition_grant(uuid,uuid,integer,text),public.gl_reserve_document(text,text),public.gl_finalize_document(text,text),public.gl_preview_document(uuid,uuid) TO authenticated;
NOTIFY pgrst,'reload schema';
COMMIT;
