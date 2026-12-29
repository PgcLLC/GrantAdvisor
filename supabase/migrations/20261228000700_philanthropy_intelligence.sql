-- Staging-only IRS 990-PF intelligence. Historical reported awards are not opportunities.
BEGIN;
CREATE TABLE grantlattice.irs_ingest_key (id boolean PRIMARY KEY CHECK(id),secret bytea NOT NULL CHECK(octet_length(secret)=32));
INSERT INTO grantlattice.irs_ingest_key VALUES(true,extensions.gen_random_bytes(32));
CREATE TABLE grantlattice.irs_archives (archive text PRIMARY KEY CHECK(archive~'^20[0-9]{2}_TEOS_XML_[0-9]{2}[A-Z]\.zip$'),cursor_member text NOT NULL DEFAULT '',complete boolean NOT NULL DEFAULT false,updated_at timestamptz NOT NULL DEFAULT now());
CREATE TABLE grantlattice.irs_filings (
 id text PRIMARY KEY CHECK(id~'^[0-9]{15,24}$'),ein text NOT NULL CHECK(ein~'^[0-9]{9}$'),funder text NOT NULL CHECK(length(funder) BETWEEN 1 AND 240),
 tax_end date NOT NULL,amended boolean NOT NULL,preselected boolean,reported_paid numeric(20,2) CHECK(reported_paid>=0),
 archive text NOT NULL REFERENCES grantlattice.irs_archives(archive),member text NOT NULL,xml_hash text NOT NULL CHECK(xml_hash~'^[0-9a-f]{64}$'),
 rows_seen integer NOT NULL CHECK(rows_seen>=0),rows_excluded integer NOT NULL CHECK(rows_excluded>=0),truncated boolean NOT NULL,imported_at timestamptz NOT NULL DEFAULT now(),
 UNIQUE(archive,member)
);
CREATE TABLE grantlattice.irs_awards (
 filing_id text NOT NULL REFERENCES grantlattice.irs_filings(id),row_number integer NOT NULL CHECK(row_number>0),recipient text NOT NULL CHECK(length(recipient) BETWEEN 1 AND 240),
 city text NOT NULL CHECK(length(city)<=100),state text NOT NULL CHECK(state~'^[A-Z]{2}$'),topic text NOT NULL,
 amount numeric(20,2) NOT NULL CHECK(amount>0 AND amount<=1000000000000),PRIMARY KEY(filing_id,row_number)
);
CREATE INDEX irs_awards_filters ON grantlattice.irs_awards(state,city,topic,filing_id);
CREATE INDEX irs_filings_tax ON grantlattice.irs_filings(ein,tax_end,amended DESC,id DESC);
CREATE VIEW grantlattice.irs_current_filings AS SELECT DISTINCT ON(ein,tax_end) * FROM grantlattice.irs_filings ORDER BY ein,tax_end,amended DESC,id DESC;
CREATE TABLE grantlattice.irs_watch (
 tenant_id uuid PRIMARY KEY REFERENCES grantlattice.tenants(id),state text NOT NULL,city text NOT NULL,topic text NOT NULL,min_amount numeric(20,2) NOT NULL CHECK(min_amount>=0),enabled boolean NOT NULL,
 revision integer NOT NULL DEFAULT 1,changed_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE grantlattice.irs_alerts (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),tenant_id uuid NOT NULL REFERENCES grantlattice.tenants(id),filing_id text NOT NULL REFERENCES grantlattice.irs_filings(id),
 match_count integer NOT NULL,match_amount numeric(22,2) NOT NULL,created_at timestamptz NOT NULL DEFAULT now(),read_at timestamptz,UNIQUE(tenant_id,filing_id)
);
CREATE TABLE grantlattice.irs_alert_run (id boolean PRIMARY KEY CHECK(id),last_run timestamptz,history_alerts integer NOT NULL DEFAULT 0,deadline_alerts integer NOT NULL DEFAULT 0,local_alerts integer NOT NULL DEFAULT 0);
INSERT INTO grantlattice.irs_alert_run(id) VALUES(true);
DO $$ DECLARE t text; BEGIN FOREACH t IN ARRAY ARRAY['irs_ingest_key','irs_archives','irs_filings','irs_awards','irs_watch','irs_alerts','irs_alert_run'] LOOP
 EXECUTE format('ALTER TABLE grantlattice.%I ENABLE ROW LEVEL SECURITY',t);EXECUTE format('ALTER TABLE grantlattice.%I FORCE ROW LEVEL SECURITY',t);
 EXECUTE format('REVOKE ALL ON grantlattice.%I FROM PUBLIC,anon,authenticated,service_role',t);END LOOP;END $$;
REVOKE ALL ON grantlattice.irs_current_filings FROM PUBLIC,anon,authenticated,service_role;
CREATE FUNCTION grantlattice.irs_valid_filter(p_state text,p_city text,p_topic text,p_min numeric) RETURNS boolean LANGUAGE sql IMMUTABLE SET search_path='' AS $$
 SELECT coalesce(p_state IN ('','AL','AK','AZ','AR','CA','CO','CT','DE','FL','GA','HI','ID','IL','IN','IA','KS','KY','LA','ME','MD','MA','MI','MN','MS','MO','MT','NE','NV','NH','NJ','NM','NY','NC','ND','OH','OK','OR','PA','RI','SC','SD','TN','TX','UT','VT','VA','WA','WV','WI','WY','DC') AND length(p_city)<=100 AND p_city!~'[[:cntrl:]]' AND
 p_topic IN ('','education','health','housing','environment','community development','arts','workforce','research','food security','youth and families','general support','other / unspecified') AND p_min BETWEEN 0 AND 1000000000000,false)
$$;
-- Dedicated HMAC secret authorizes public-source ingestion only. No tenant data or table access.
CREATE FUNCTION public.gl_irs_worker(p_payload text,p_mac text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE s bytea;j jsonb;f jsonb;a jsonb;arc text;old_cursor text;new_cursor text;is_done boolean;n integer:=0;aw integer:=0;existing text;cnt integer;rowcnt integer;
BEGIN
 SELECT secret INTO s FROM grantlattice.irs_ingest_key WHERE id;
 IF coalesce(length(p_payload),0) NOT BETWEEN 2 AND 700000 OR coalesce(p_mac,'')!~'^[0-9a-f]{64}$' OR encode(extensions.hmac(convert_to(p_payload,'UTF8'),s,'sha256'),'hex') IS DISTINCT FROM p_mac THEN RAISE EXCEPTION 'Ingest attestation denied' USING ERRCODE='42501'; END IF;
 j:=p_payload::jsonb;
 IF coalesce(abs(extract(epoch FROM now())-(j->>'issued')::numeric)>300,true) THEN RAISE EXCEPTION 'Ingest attestation expired' USING ERRCODE='42501'; END IF;
 IF j->>'action'='state' THEN RETURN jsonb_build_object('archives',coalesce((SELECT jsonb_agg(jsonb_build_object('archive',archive,'cursor',cursor_member,'complete',complete)) FROM grantlattice.irs_archives),'[]'),'filings',(SELECT count(*) FROM grantlattice.irs_filings),'awards',(SELECT count(*) FROM grantlattice.irs_awards),'filing_cap',5000,'award_cap',75000); END IF;
 IF j->>'action' IS DISTINCT FROM 'batch' THEN RAISE EXCEPTION 'Invalid ingest action' USING ERRCODE='22023'; END IF;
 arc:=j->>'archive';new_cursor:=j->>'cursor';is_done:=(j->>'complete')::boolean;
 IF coalesce(arc,'')!~'^20[0-9]{2}_TEOS_XML_[0-9]{2}[A-Z]\.zip$' OR length(coalesce(new_cursor,''))>120 OR new_cursor IS NULL OR is_done IS NULL OR jsonb_typeof(j->'filings') IS DISTINCT FROM 'array' OR jsonb_array_length(j->'filings')>15 THEN RAISE EXCEPTION 'Invalid batch' USING ERRCODE='22023'; END IF;
 PERFORM pg_advisory_xact_lock(hashtextextended('grantlattice-irs-ingest',0));
 INSERT INTO grantlattice.irs_archives(archive) VALUES(arc) ON CONFLICT DO NOTHING;
 SELECT cursor_member INTO old_cursor FROM grantlattice.irs_archives WHERE archive=arc AND NOT complete FOR UPDATE;
 IF old_cursor IS NULL OR old_cursor IS DISTINCT FROM j->>'expected_cursor' OR new_cursor<old_cursor OR (new_cursor=old_cursor AND NOT is_done) THEN RAISE EXCEPTION 'Archive cursor changed' USING ERRCODE='23505'; END IF;
 SELECT count(*) INTO cnt FROM grantlattice.irs_filings;SELECT count(*) INTO rowcnt FROM grantlattice.irs_awards;
 FOR f IN SELECT value FROM jsonb_array_elements(j->'filings') LOOP
  IF coalesce(f->>'id','')!~'^[0-9]{15,24}$' OR coalesce(f->>'ein','')!~'^[0-9]{9}$' OR coalesce(length(f->>'member'),0) NOT BETWEEN 1 AND 120 OR f->>'member'<=old_cursor OR f->>'member'>new_cursor OR (f->>'id') IS DISTINCT FROM substring(f->>'member' FROM '[0-9]{15,24}') OR coalesce(f->>'xml_hash','')!~'^[0-9a-f]{64}$' OR jsonb_typeof(f->'awards') IS DISTINCT FROM 'array' OR jsonb_array_length(f->'awards')>1000 OR (f->>'tax_end')::date NOT BETWEEN DATE '1990-01-01' AND current_date THEN RAISE EXCEPTION 'Invalid filing' USING ERRCODE='22023'; END IF;
  SELECT xml_hash INTO existing FROM grantlattice.irs_filings WHERE id=f->>'id';
  IF existing IS NOT NULL THEN IF existing IS DISTINCT FROM f->>'xml_hash' THEN RAISE EXCEPTION 'Filing identity conflict' USING ERRCODE='23505'; END IF;CONTINUE;END IF;
  IF cnt+n>=5000 OR rowcnt+aw+jsonb_array_length(f->'awards')>75000 THEN RAISE EXCEPTION 'Staging IRS storage cap reached' USING ERRCODE='54000';END IF;
  INSERT INTO grantlattice.irs_filings(id,ein,funder,tax_end,amended,preselected,reported_paid,archive,member,xml_hash,rows_seen,rows_excluded,truncated)
  VALUES(f->>'id',f->>'ein',f->>'funder',(f->>'tax_end')::date,(f->>'amended')::boolean,(f->>'preselected')::boolean,(f->>'reported_paid')::numeric,arc,f->>'member',f->>'xml_hash',(f->>'rows_seen')::int,(f->>'rows_excluded')::int,(f->>'truncated')::boolean);
  n:=n+1;
  FOR a IN SELECT value FROM jsonb_array_elements(f->'awards') LOOP
   IF NOT grantlattice.irs_valid_filter(a->>'state',a->>'city',a->>'topic',(a->>'amount')::numeric) OR a->>'state'='' OR a->>'topic'='' THEN RAISE EXCEPTION 'Invalid award' USING ERRCODE='22023'; END IF;
   INSERT INTO grantlattice.irs_awards VALUES(f->>'id',(a->>'row_number')::int,a->>'recipient',a->>'city',a->>'state',a->>'topic',(a->>'amount')::numeric);aw:=aw+1;
  END LOOP;
 END LOOP;
 UPDATE grantlattice.irs_archives SET cursor_member=new_cursor,complete=is_done,updated_at=now() WHERE archive=arc;
 RETURN jsonb_build_object('filings_added',n,'awards_added',aw,'cursor',new_cursor,'complete',is_done);
END $$;
CREATE FUNCTION public.gl_irs_status() RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT jsonb_build_object('status','ok','version','20261228000700','filings',(SELECT count(*) FROM grantlattice.irs_current_filings),'awards',(SELECT count(*) FROM grantlattice.irs_awards a JOIN grantlattice.irs_current_filings f ON f.id=a.filing_id),'states',(SELECT count(DISTINCT a.state) FROM grantlattice.irs_awards a JOIN grantlattice.irs_current_filings f ON f.id=a.filing_id),'last_import',(SELECT max(imported_at) FROM grantlattice.irs_filings),'last_alert_run',(SELECT last_run FROM grantlattice.irs_alert_run WHERE id))
$$;
CREATE FUNCTION public.gl_irs_search(p_state text,p_city text,p_topic text,p_min numeric,p_offset integer) RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
DECLARE r jsonb;n integer;
BEGIN
 PERFORM grantlattice.workspace_actor();
 IF NOT grantlattice.irs_valid_filter(p_state,p_city,p_topic,p_min) OR p_offset IS NULL OR p_offset NOT BETWEEN 0 AND 5000 THEN RAISE EXCEPTION 'Invalid research filters' USING ERRCODE='22023';END IF;
 WITH matched AS (SELECT a.filing_id,count(*) AS match_count,sum(a.amount) AS match_amount,min(a.amount) AS min_award,max(a.amount) AS max_award,array_agg(DISTINCT a.topic ORDER BY a.topic) AS topics
 FROM grantlattice.irs_awards a JOIN grantlattice.irs_current_filings f ON f.id=a.filing_id WHERE (p_state='' OR a.state=p_state) AND (p_city='' OR lower(a.city)=lower(btrim(p_city))) AND (p_topic='' OR a.topic=p_topic) AND a.amount>=p_min GROUP BY a.filing_id),
 page AS (SELECT m.*,f.ein,f.funder,f.tax_end,f.preselected,f.reported_paid,f.archive,f.member,f.xml_hash,f.rows_seen,f.rows_excluded,f.truncated,
 'https://apps.irs.gov/pub/epostcard/990/xml/'||left(f.archive,4)||'/'||f.archive AS source_url,
 (SELECT coalesce(jsonb_agg(to_jsonb(x)),'[]') FROM (SELECT a.recipient,a.city,a.state,a.topic,a.amount FROM grantlattice.irs_awards a WHERE a.filing_id=m.filing_id AND (p_state='' OR a.state=p_state) AND (p_city='' OR lower(a.city)=lower(btrim(p_city))) AND (p_topic='' OR a.topic=p_topic) AND a.amount>=p_min ORDER BY a.amount DESC,a.row_number LIMIT 5)x) AS examples
 FROM matched m JOIN grantlattice.irs_current_filings f ON f.id=m.filing_id ORDER BY m.match_count DESC,m.match_amount DESC,f.tax_end DESC,f.id LIMIT 30 OFFSET p_offset)
 SELECT (SELECT count(*) FROM matched),coalesce((SELECT jsonb_agg(to_jsonb(page)) FROM page),'[]') INTO n,r;
 RETURN jsonb_build_object('total',n,'offset',p_offset,'records',r,'status',public.gl_irs_status());
END $$;
CREATE FUNCTION public.gl_irs_watch_set(p_tenant uuid,p_state text,p_city text,p_topic text,p_min numeric,p_enabled boolean,p_revision integer) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE u grantlattice.users;old grantlattice.irs_watch;
BEGIN
 u:=grantlattice.require_member(p_tenant,ARRAY['owner','manager']);
 IF NOT grantlattice.irs_valid_filter(p_state,p_city,p_topic,p_min) OR p_enabled IS NULL OR p_revision IS NULL OR (p_enabled AND p_state='' AND p_city='' AND p_topic='') THEN RAISE EXCEPTION 'Choose a geography or topic before enabling alerts' USING ERRCODE='22023';END IF;
 PERFORM pg_advisory_xact_lock(hashtextextended('irs-watch:'||p_tenant::text,0));SELECT * INTO old FROM grantlattice.irs_watch WHERE tenant_id=p_tenant;
 IF coalesce(old.revision,0)<>p_revision THEN RAISE EXCEPTION 'Watch revision changed' USING ERRCODE='23505';END IF;
 INSERT INTO grantlattice.irs_watch VALUES(p_tenant,p_state,btrim(p_city),p_topic,p_min,p_enabled,1,now()) ON CONFLICT(tenant_id) DO UPDATE SET state=excluded.state,city=excluded.city,topic=excluded.topic,min_amount=excluded.min_amount,enabled=excluded.enabled,revision=grantlattice.irs_watch.revision+1,changed_at=now();
 INSERT INTO grantlattice.audit_events(tenant_id,actor_id,action,resource_id) VALUES(p_tenant,u.id,'philanthropy.watch.updated',p_tenant);
 RETURN jsonb_build_object('saved',true);
END $$;
-- Alert runner is not callable by end users; it never sends email or exposes tenant information.
CREATE FUNCTION grantlattice.irs_generate_alerts() RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE n integer;d integer;l_count integer;
BEGIN
 INSERT INTO grantlattice.irs_alerts(tenant_id,filing_id,match_count,match_amount)
 SELECT w.tenant_id,f.id,count(*)::integer,sum(a.amount) FROM grantlattice.irs_watch w JOIN grantlattice.irs_current_filings f ON f.imported_at>=w.changed_at JOIN grantlattice.irs_awards a ON a.filing_id=f.id
 WHERE w.enabled AND (w.state='' OR a.state=w.state) AND (w.city='' OR lower(a.city)=lower(w.city)) AND (w.topic='' OR a.topic=w.topic) AND a.amount>=w.min_amount GROUP BY w.tenant_id,f.id ON CONFLICT DO NOTHING;
 GET DIAGNOSTICS n=ROW_COUNT;
 INSERT INTO grantlattice.funding_alerts(tenant_id,opportunity_id,kind,message,dedupe_key)
 SELECT g.tenant_id,o.id,'Deadline approaching','Source-listed deadline within 14 days: '||o.title||' ('||o.deadline::text||'). Confirm current status and closing time.','deadline:'||o.id::text||':'||o.deadline::text
 FROM grantlattice.grants g JOIN grantlattice.opportunities o ON o.id=g.opportunity_id LEFT JOIN grantlattice.local_funding_catalog l ON l.opportunity_id=o.id
 WHERE g.stage IN ('Evaluating','Pursuing','Drafting') AND o.deadline BETWEEN current_date AND current_date+14 AND ( (o.source_id='grants.gov' AND o.status='posted') OR (o.source_id='local-philanthropy' AND grantlattice.local_status(l.access_mode,l.opens_on,o.deadline,l.reviewed_on,current_date)='open')) ON CONFLICT DO NOTHING;
 GET DIAGNOSTICS d=ROW_COUNT;
 INSERT INTO grantlattice.funding_alerts(tenant_id,opportunity_id,kind,message,dedupe_key)
 SELECT w.tenant_id,o.id,'Local funding match','Reviewed local lead matching your funding watch: '||o.title||' — '||o.funder||'. Confirm application access and eligibility.','local-watch:'||o.id::text||':'||l.reviewed_on::text||':'||grantlattice.local_status(l.access_mode,l.opens_on,o.deadline,l.reviewed_on,current_date)
 FROM grantlattice.irs_watch w CROSS JOIN grantlattice.local_funding_catalog l JOIN grantlattice.opportunities o ON o.id=l.opportunity_id
 WHERE w.enabled AND (w.topic='' OR w.topic=ANY(l.topics)) AND (w.min_amount=0 OR o.amount>=w.min_amount)
 AND grantlattice.local_status(l.access_mode,l.opens_on,o.deadline,l.reviewed_on,current_date) IN ('open','rolling','inquiry','upcoming')
 AND EXISTS(SELECT 1 FROM jsonb_array_elements(l.areas) a WHERE (w.state='' OR a->>'state'=w.state) AND (w.city='' OR (w.state<>'' AND (a->>'wide')::boolean) OR EXISTS(SELECT 1 FROM jsonb_array_elements_text(a->'aliases') alias WHERE grantlattice.local_normalize(alias)=grantlattice.local_normalize(w.city)))) ON CONFLICT DO NOTHING;
 GET DIAGNOSTICS l_count=ROW_COUNT;
 UPDATE grantlattice.irs_alert_run SET last_run=now(),history_alerts=n,deadline_alerts=d,local_alerts=l_count WHERE id;
 RETURN jsonb_build_object('historical_alerts',n,'deadline_alerts',d,'local_alerts',l_count);
END $$;
CREATE FUNCTION public.gl_irs_alerts(p_tenant uuid) RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
BEGIN
 PERFORM grantlattice.require_member(p_tenant,ARRAY['owner','manager','reviewer','viewer']);
 RETURN jsonb_build_object('watch',coalesce((SELECT to_jsonb(w)-'tenant_id' FROM grantlattice.irs_watch w WHERE w.tenant_id=p_tenant),jsonb_build_object('state','','city','','topic','','min_amount',0,'enabled',false,'revision',0)),
 'history',coalesce((SELECT jsonb_agg(to_jsonb(q) ORDER BY q.created_at DESC) FROM (SELECT a.id,a.created_at,a.match_count,a.match_amount,f.funder,f.ein,f.tax_end,f.archive,f.member FROM grantlattice.irs_alerts a JOIN grantlattice.irs_filings f ON f.id=a.filing_id WHERE a.tenant_id=p_tenant ORDER BY a.created_at DESC LIMIT 100)q),'[]'),
 'deadlines',coalesce((SELECT jsonb_agg(to_jsonb(q) ORDER BY q.created_at DESC) FROM (SELECT kind,message,created_at FROM grantlattice.funding_alerts WHERE tenant_id=p_tenant ORDER BY created_at DESC LIMIT 100)q),'[]'),
 'last_run',(SELECT last_run FROM grantlattice.irs_alert_run WHERE id));
END $$;
REVOKE ALL ON FUNCTION grantlattice.irs_valid_filter(text,text,text,numeric),public.gl_irs_worker(text,text),public.gl_irs_status(),public.gl_irs_search(text,text,text,numeric,integer),public.gl_irs_watch_set(uuid,text,text,text,numeric,boolean,integer),grantlattice.irs_generate_alerts(),public.gl_irs_alerts(uuid) FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION public.gl_irs_worker(text,text),public.gl_irs_status() TO anon;
GRANT EXECUTE ON FUNCTION public.gl_irs_status(),public.gl_irs_search(text,text,text,numeric,integer),public.gl_irs_watch_set(uuid,text,text,text,numeric,boolean,integer),public.gl_irs_alerts(uuid) TO authenticated;
CREATE EXTENSION IF NOT EXISTS pg_cron WITH SCHEMA pg_catalog;
SELECT cron.schedule('grantlattice-staging-philanthropy-alerts','15 13 * * *',$job$SELECT grantlattice.irs_generate_alerts();$job$);
NOTIFY pgrst,'reload schema';
COMMIT;
