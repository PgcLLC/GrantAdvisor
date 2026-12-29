-- Staging: multi-location portfolios, searches and recurring in-app alerts.
BEGIN;
CREATE TABLE grantlattice.funding_watch_profiles (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 tenant_id uuid NOT NULL REFERENCES grantlattice.tenants(id),
 name text NOT NULL CHECK(length(btrim(name)) BETWEEN 1 AND 80),
 scopes jsonb NOT NULL CHECK(jsonb_typeof(scopes)='array' AND jsonb_array_length(scopes) BETWEEN 1 AND 12),
 topic text NOT NULL, min_amount numeric(20,2) NOT NULL CHECK(min_amount BETWEEN 0 AND 1000000000000),
 cadence text NOT NULL CHECK(cadence IN ('daily','weekly')), enabled boolean NOT NULL,
 revision integer NOT NULL DEFAULT 1, changed_at timestamptz NOT NULL DEFAULT now(), last_checked timestamptz
);
CREATE INDEX funding_watch_profiles_tenant ON grantlattice.funding_watch_profiles(tenant_id);
ALTER TABLE grantlattice.funding_watch_profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE grantlattice.funding_watch_profiles FORCE ROW LEVEL SECURITY;
REVOKE ALL ON grantlattice.funding_watch_profiles FROM PUBLIC,anon,authenticated,service_role;

-- State is mandatory; a county is a Census FIPS, not a free-text county guess.
CREATE FUNCTION grantlattice.multi_scopes(p_scopes jsonb) RETURNS jsonb
LANGUAGE plpgsql STABLE SET search_path='' AS $$
DECLARE s jsonb;t text;k text;v text; result jsonb:='[]'::jsonb; canon jsonb; county_name text;
BEGIN
 IF p_scopes IS NULL OR jsonb_typeof(p_scopes)<>'array' THEN RAISE EXCEPTION 'Choose locations' USING ERRCODE='22023'; END IF;
 IF jsonb_array_length(p_scopes) NOT BETWEEN 1 AND 12 THEN RAISE EXCEPTION 'Choose 1 to 12 locations' USING ERRCODE='22023'; END IF;
 FOR s IN SELECT value FROM jsonb_array_elements(p_scopes) LOOP
  IF jsonb_typeof(s)<>'object' OR NOT (s ?& ARRAY['state','kind','value']) OR (s - ARRAY['state','kind','value'])<>'{}'::jsonb OR
     jsonb_typeof(s->'state')<>'string' OR jsonb_typeof(s->'kind')<>'string' OR jsonb_typeof(s->'value')<>'string'
     THEN RAISE EXCEPTION 'Invalid location' USING ERRCODE='22023'; END IF;
  t:=s->>'state';k:=s->>'kind';v:=btrim(s->>'value');
  IF t='' OR NOT grantlattice.irs_valid_filter(t,v,'',0) OR k NOT IN ('state','city','county') OR
   (k='state' AND v<>'') OR (k='city' AND (v='' OR grantlattice.irs_city_key(v)='')) OR (k='county' AND v!~'^[0-9]{5}$')
   THEN RAISE EXCEPTION 'Invalid location' USING ERRCODE='22023'; END IF;
  IF k='county' THEN
   IF NOT coalesce((SELECT ready FROM grantlattice.irs_geo_reference WHERE id),false) THEN RAISE EXCEPTION 'County reference not ready' USING ERRCODE='55000'; END IF;
   SELECT name INTO county_name FROM grantlattice.irs_counties WHERE state=t AND fips=v;
   IF county_name IS NULL THEN RAISE EXCEPTION 'County is outside selected state' USING ERRCODE='22023'; END IF;
  END IF;
  canon:=jsonb_build_object('state',t,'kind',k,'value',CASE WHEN k='city' THEN lower(v) ELSE v END);
  IF result @> jsonb_build_array(canon) THEN RAISE EXCEPTION 'Duplicate location' USING ERRCODE='22023'; END IF;
  result:=result||jsonb_build_array(canon);
 END LOOP;
 RETURN result;
END $$;
CREATE FUNCTION grantlattice.multi_local_match(s jsonb,a jsonb) RETURNS boolean
LANGUAGE sql STABLE SET search_path='' AS $$
 SELECT s->>'state'=a->>'state' AND (
 s->>'kind'='state' OR coalesce((a->>'wide')::boolean,false) OR EXISTS(
 SELECT 1 FROM (SELECT a->>'label' AS alias UNION ALL SELECT jsonb_array_elements_text(a->'aliases')) b
 WHERE grantlattice.local_normalize(b.alias)=grantlattice.local_normalize(CASE WHEN s->>'kind'='county'
 THEN (SELECT name FROM grantlattice.irs_counties WHERE state=s->>'state' AND fips=s->>'value') ELSE s->>'value' END)))
$$;
CREATE FUNCTION grantlattice.multi_history_match(s jsonb,p_state text,p_city text) RETURNS boolean
LANGUAGE sql STABLE SET search_path='' AS $$
 SELECT s->>'state'=p_state AND (s->>'kind'='state' OR
 (s->>'kind'='city' AND grantlattice.irs_city_key(s->>'value')=grantlattice.irs_city_key(p_city)) OR
 (s->>'kind'='county' AND EXISTS(SELECT 1 FROM grantlattice.irs_place_counties p WHERE p.state=p_state AND p.fips=s->>'value' AND p.city_key=grantlattice.irs_city_key(p_city))))
$$;

CREATE FUNCTION public.gl_multi_local_search(p_scopes jsonb,p_topic text,p_min numeric,p_status text,p_offset integer) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
DECLARE scopes jsonb; n integer; r jsonb;
BEGIN
 PERFORM grantlattice.workspace_actor();
 scopes:=grantlattice.multi_scopes(p_scopes);
 IF NOT grantlattice.irs_valid_filter('','',p_topic,p_min) OR p_status IS NULL OR p_status NOT IN ('','actionable','upcoming','research') OR p_offset IS NULL OR p_offset NOT BETWEEN 0 AND 5000 THEN RAISE EXCEPTION 'Invalid filters' USING ERRCODE='22023'; END IF;
 WITH eligible AS (
 SELECT o.id,o.source_id,o.source_url,o.title,o.funder,o.geography,o.amount,o.currency,o.deadline,o.description,o.sector,o.applicant_type,l.eligibility,l.funder_type,l.window_note,l.reviewed_on,
 grantlattice.local_status(l.access_mode,l.opens_on,o.deadline,l.reviewed_on,current_date) status,
 (SELECT jsonb_agg(s ORDER BY ord) FROM jsonb_array_elements(scopes) WITH ORDINALITY AS x(s,ord)
  WHERE EXISTS(SELECT 1 FROM jsonb_array_elements(l.areas) a WHERE grantlattice.multi_local_match(s,a))) AS matched_locations
 FROM grantlattice.local_funding_catalog l JOIN grantlattice.opportunities o ON o.id=l.opportunity_id
 WHERE (p_topic='' OR p_topic=ANY(l.topics)) AND (p_min=0 OR o.amount>=p_min)
 ), matched AS (
 SELECT *,CASE WHEN status IN ('open','rolling','inquiry') THEN 0 WHEN status='upcoming' THEN 1 ELSE 2 END priority
 FROM eligible WHERE matched_locations IS NOT NULL AND (p_status='' OR (p_status='actionable' AND status IN ('open','rolling','inquiry')) OR (p_status='upcoming' AND status='upcoming') OR (p_status='research' AND status IN ('portal','invitation','closed','verify')))
 ), page AS (SELECT * FROM matched ORDER BY priority,deadline NULLS LAST,funder,title,id LIMIT 30 OFFSET p_offset)
 SELECT (SELECT count(*) FROM matched),coalesce((SELECT jsonb_agg(to_jsonb(page) ORDER BY priority,deadline NULLS LAST,funder,title,id) FROM page),'[]'::jsonb) INTO n,r;
 RETURN jsonb_build_object('total',n,'offset',p_offset,'records',r,'status',public.gl_local_funding_status());
END $$;

CREATE FUNCTION public.gl_multi_history_search(p_scopes jsonb,p_topic text,p_min numeric,p_offset integer) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
DECLARE scopes jsonb;n integer;r jsonb;
BEGIN
 PERFORM grantlattice.workspace_actor();
 scopes:=grantlattice.multi_scopes(p_scopes);
 IF NOT grantlattice.irs_valid_filter('','',p_topic,p_min) OR p_offset IS NULL OR p_offset NOT BETWEEN 0 AND 5000 THEN RAISE EXCEPTION 'Invalid filters' USING ERRCODE='22023'; END IF;
 WITH eligible AS (
 SELECT a.* FROM grantlattice.irs_awards a JOIN grantlattice.irs_current_filings f ON f.id=a.filing_id
 WHERE (p_topic='' OR a.topic=p_topic) AND a.amount>=p_min AND EXISTS(SELECT 1 FROM jsonb_array_elements(scopes) s WHERE grantlattice.multi_history_match(s,a.state,a.city))
 ), matched AS (
 SELECT filing_id,count(*) AS match_count,sum(amount) AS match_amount,min(amount) AS min_award,max(amount) AS max_award,array_agg(DISTINCT topic ORDER BY topic) AS topics FROM eligible GROUP BY filing_id
 ), page AS (
 SELECT m.*,f.ein,f.funder,f.tax_end,f.preselected,f.reported_paid,f.archive,f.member,f.rows_excluded,f.truncated,
 (SELECT coalesce(jsonb_agg(s ORDER BY ord),'[]'::jsonb) FROM jsonb_array_elements(scopes) WITH ORDINALITY AS x(s,ord)
 WHERE EXISTS(SELECT 1 FROM eligible a WHERE a.filing_id=m.filing_id AND grantlattice.multi_history_match(s,a.state,a.city))) AS matched_locations,
 (SELECT coalesce(jsonb_agg(to_jsonb(x)),'[]'::jsonb) FROM (SELECT recipient,city,state,topic,amount FROM eligible a WHERE a.filing_id=m.filing_id ORDER BY amount DESC,row_number LIMIT 5)x) AS examples
 FROM matched m JOIN grantlattice.irs_current_filings f ON f.id=m.filing_id ORDER BY m.match_count DESC,m.match_amount DESC,f.tax_end DESC,f.id LIMIT 30 OFFSET p_offset
 )
 SELECT (SELECT count(*) FROM matched),coalesce((SELECT jsonb_agg(to_jsonb(page) ORDER BY match_count DESC,match_amount DESC,tax_end DESC,ein,member) FROM page),'[]'::jsonb) INTO n,r;
 RETURN jsonb_build_object('total',n,'offset',p_offset,'records',r,'status',public.gl_irs_status());
END $$;

CREATE FUNCTION public.gl_multi_watch_list(p_tenant uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
BEGIN
 PERFORM grantlattice.require_member(p_tenant,ARRAY['owner','manager','reviewer','viewer']);
 RETURN jsonb_build_object('profiles',coalesce((SELECT jsonb_agg(to_jsonb(w)-'tenant_id' ORDER BY w.name,w.id) FROM grantlattice.funding_watch_profiles w WHERE tenant_id=p_tenant),'[]'), 'inbox',public.gl_irs_alerts(p_tenant)||jsonb_build_object('deadlines',coalesce((SELECT jsonb_agg(to_jsonb(q) ORDER BY q.created_at DESC) FROM (
 SELECT a.kind,a.message,a.created_at,o.source_url,o.source_id FROM grantlattice.funding_alerts a JOIN grantlattice.opportunities o ON o.id=a.opportunity_id
 WHERE a.tenant_id=p_tenant ORDER BY a.created_at DESC LIMIT 100)q),'[]')));
END $$;
CREATE FUNCTION public.gl_multi_watch_save(p_tenant uuid,p_id uuid,p_revision integer,p_name text,p_scopes jsonb,p_topic text,p_min numeric,p_cadence text,p_enabled boolean) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE u grantlattice.users;w grantlattice.funding_watch_profiles;validated_scopes jsonb; saved uuid;
BEGIN
 u:=grantlattice.require_member(p_tenant,ARRAY['owner','manager']);
 validated_scopes:=grantlattice.multi_scopes(p_scopes);
 IF p_name IS NULL OR length(btrim(p_name)) NOT BETWEEN 1 AND 80 OR p_name~'[[:cntrl:]]' OR NOT grantlattice.irs_valid_filter('','',p_topic,p_min) OR p_cadence IS NULL OR p_cadence NOT IN ('daily','weekly') OR p_enabled IS NULL OR p_revision IS NULL OR p_revision<0 THEN RAISE EXCEPTION 'Invalid watch' USING ERRCODE='22023'; END IF;
 PERFORM pg_advisory_xact_lock(hashtextextended('multi-watch:'||p_tenant::text,0));
 IF p_id IS NULL THEN
  IF p_revision<>0 OR (SELECT count(*) FROM grantlattice.funding_watch_profiles WHERE tenant_id=p_tenant)>=20 THEN RAISE EXCEPTION 'Profile limit or invalid revision' USING ERRCODE='22023'; END IF;
  INSERT INTO grantlattice.funding_watch_profiles(tenant_id,name,scopes,topic,min_amount,cadence,enabled) VALUES(p_tenant,btrim(p_name),validated_scopes,p_topic,p_min,p_cadence,p_enabled) RETURNING id INTO saved;
 ELSE
  SELECT * INTO w FROM grantlattice.funding_watch_profiles WHERE id=p_id AND tenant_id=p_tenant FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Profile unavailable' USING ERRCODE='42501'; END IF;
  IF w.revision<>p_revision THEN RAISE EXCEPTION 'Watch revision changed' USING ERRCODE='23505'; END IF;
  UPDATE grantlattice.funding_watch_profiles SET name=btrim(p_name),scopes=validated_scopes,topic=p_topic,min_amount=p_min,cadence=p_cadence,enabled=p_enabled,revision=revision+1,
   changed_at=CASE WHEN w.scopes<>validated_scopes OR w.topic<>p_topic OR w.min_amount<>p_min OR (NOT w.enabled AND p_enabled) THEN now() ELSE w.changed_at END,
   last_checked=NULL WHERE id=p_id AND tenant_id=p_tenant RETURNING id INTO saved;
 END IF;
 INSERT INTO grantlattice.audit_events(tenant_id,actor_id,action,resource_id) VALUES(p_tenant,u.id,'philanthropy.multi_watch.updated',saved);
 RETURN jsonb_build_object('id',saved,'saved',true);
END $$;
CREATE FUNCTION public.gl_multi_watch_delete(p_tenant uuid,p_id uuid,p_revision integer) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE u grantlattice.users;w grantlattice.funding_watch_profiles;
BEGIN
 u:=grantlattice.require_member(p_tenant,ARRAY['owner','manager']);
 PERFORM pg_advisory_xact_lock(hashtextextended('multi-watch:'||p_tenant::text,0));
 SELECT * INTO w FROM grantlattice.funding_watch_profiles WHERE id=p_id AND tenant_id=p_tenant FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Profile unavailable' USING ERRCODE='42501'; END IF;
 IF w.revision IS DISTINCT FROM p_revision THEN RAISE EXCEPTION 'Watch revision changed' USING ERRCODE='23505'; END IF;
 DELETE FROM grantlattice.funding_watch_profiles WHERE id=p_id AND tenant_id=p_tenant;
 INSERT INTO grantlattice.audit_events(tenant_id,actor_id,action,resource_id) VALUES(p_tenant,u.id,'philanthropy.multi_watch.deleted',p_id);
 RETURN jsonb_build_object('deleted',true);
END $$;

-- Existing inbox constraints deduplicate across both multi-location and legacy watches.
CREATE FUNCTION grantlattice.multi_generate_alerts() RETURNS jsonb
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
 SELECT t.tenant_id,o.id,'Local funding match','Reviewed local lead matching your funding watch: '||o.title||' — '||o.funder||'. Confirm application access and eligibility.',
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
CREATE FUNCTION public.gl_multi_funding_status() RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$ SELECT jsonb_build_object('status','ok','version','20261229000100','county_ready',coalesce((SELECT ready FROM grantlattice.irs_geo_reference WHERE id),false)) $$;
REVOKE ALL ON FUNCTION grantlattice.multi_scopes(jsonb),grantlattice.multi_local_match(jsonb,jsonb),grantlattice.multi_history_match(jsonb,text,text),grantlattice.multi_generate_alerts(),
 public.gl_multi_local_search(jsonb,text,numeric,text,integer),public.gl_multi_history_search(jsonb,text,numeric,integer),public.gl_multi_watch_list(uuid),
 public.gl_multi_watch_save(uuid,uuid,integer,text,jsonb,text,numeric,text,boolean),public.gl_multi_watch_delete(uuid,uuid,integer),public.gl_multi_funding_status() FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION public.gl_multi_local_search(jsonb,text,numeric,text,integer),public.gl_multi_history_search(jsonb,text,numeric,integer),public.gl_multi_watch_list(uuid),
 public.gl_multi_watch_save(uuid,uuid,integer,text,jsonb,text,numeric,text,boolean),public.gl_multi_watch_delete(uuid,uuid,integer) TO authenticated;
GRANT EXECUTE ON FUNCTION public.gl_multi_funding_status() TO anon,authenticated;
SELECT cron.schedule('grantlattice-staging-multilocation-alerts','25 13 * * *',$job$SELECT grantlattice.multi_generate_alerts();$job$);
NOTIFY pgrst,'reload schema';
COMMIT;
