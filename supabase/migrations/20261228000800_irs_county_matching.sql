-- Staging only: versioned 2020 Census county equivalents / place crosswalk.
-- IRS city is a reported mailing place; never infer exact county or service area.
BEGIN;
CREATE TABLE grantlattice.irs_geo_reference (
 id boolean PRIMARY KEY CHECK(id), county_hash text NOT NULL CHECK(county_hash~'^[0-9a-f]{64}$'),
 place_hash text NOT NULL CHECK(place_hash~'^[0-9a-f]{64}$'),
 expected_counties int NOT NULL CHECK(expected_counties BETWEEN 3000 AND 3300),
 expected_places int NOT NULL CHECK(expected_places BETWEEN 30000 AND 40000),
 ready boolean NOT NULL DEFAULT false, loaded_at timestamptz);
CREATE TABLE grantlattice.irs_counties (
 fips text PRIMARY KEY CHECK(fips~'^[0-9]{5}$'), state text NOT NULL CHECK(state~'^[A-Z]{2}$'),
 name text NOT NULL CHECK(length(name) BETWEEN 1 AND 120), UNIQUE(fips,state));
CREATE TABLE grantlattice.irs_place_counties (
 state text NOT NULL, fips text NOT NULL, place_id text NOT NULL CHECK(place_id~'^[0-9]{5}$'),
 city_key text NOT NULL CHECK(length(city_key) BETWEEN 1 AND 120),
 PRIMARY KEY(state,fips,place_id), FOREIGN KEY(fips,state) REFERENCES grantlattice.irs_counties(fips,state));
CREATE INDEX irs_place_counties_city ON grantlattice.irs_place_counties(state,city_key,fips);
CREATE FUNCTION grantlattice.irs_city_key(s text) RETURNS text LANGUAGE sql IMMUTABLE STRICT SET search_path='' AS $$
 SELECT lower(regexp_replace(btrim(s),'[[:space:]]+',' ','g'))
$$;
CREATE INDEX irs_awards_city_key ON grantlattice.irs_awards(state,grantlattice.irs_city_key(city),filing_id);
DO $$ DECLARE t text; BEGIN FOREACH t IN ARRAY ARRAY['irs_geo_reference','irs_counties','irs_place_counties'] LOOP
 EXECUTE format('ALTER TABLE grantlattice.%I ENABLE ROW LEVEL SECURITY',t);
 EXECUTE format('ALTER TABLE grantlattice.%I FORCE ROW LEVEL SECURITY',t);
 EXECUTE format('REVOKE ALL ON grantlattice.%I FROM PUBLIC,anon,authenticated,service_role',t);
 END LOOP; END $$;
CREATE FUNCTION public.gl_irs_county_status() RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT jsonb_build_object('version','20261228000800','vintage','2020 Census','status',CASE WHEN coalesce((SELECT ready FROM grantlattice.irs_geo_reference WHERE id),false) THEN 'ok' ELSE 'pending' END,
 'counties',(SELECT count(*) FROM grantlattice.irs_counties),'places',(SELECT count(*) FROM grantlattice.irs_place_counties),
 'jurisdictions',(SELECT count(DISTINCT state) FROM grantlattice.irs_counties),'loaded_at',(SELECT loaded_at FROM grantlattice.irs_geo_reference WHERE id))
$$;
-- Same restricted ingestion attestation as the IRS worker, with only reference-table writes.
CREATE FUNCTION public.gl_irs_county_worker(p_payload text,p_mac text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE s bytea;j jsonb; meta grantlattice.irs_geo_reference; v jsonb; k text; rows_count integer; n integer; m integer;
BEGIN
 SELECT secret INTO s FROM grantlattice.irs_ingest_key WHERE id;
 IF coalesce(length(p_payload),0) NOT BETWEEN 2 AND 500000 OR coalesce(p_mac,'')!~'^[0-9a-f]{64}$' OR encode(extensions.hmac(convert_to(p_payload,'UTF8'),s,'sha256'),'hex') IS DISTINCT FROM p_mac THEN RAISE EXCEPTION 'Ingest attestation denied' USING ERRCODE='42501'; END IF;
 j:=p_payload::jsonb;
 IF coalesce(abs(extract(epoch FROM now())-(j->>'issued')::numeric)>300,true) THEN RAISE EXCEPTION 'Ingest attestation expired' USING ERRCODE='42501'; END IF;
 PERFORM pg_advisory_xact_lock(hashtextextended('grantlattice-irs-county-reference',0));
 SELECT * INTO meta FROM grantlattice.irs_geo_reference WHERE id FOR UPDATE;
 k:=j->>'action';
 IF k='begin' THEN
  INSERT INTO grantlattice.irs_geo_reference(id,county_hash,place_hash,expected_counties,expected_places)
  VALUES(true,j->>'county_hash',j->>'place_hash',(j->>'counties')::int,(j->>'places')::int) ON CONFLICT DO NOTHING;
  SELECT * INTO meta FROM grantlattice.irs_geo_reference WHERE id;
  IF meta.county_hash IS DISTINCT FROM j->>'county_hash' OR meta.place_hash IS DISTINCT FROM j->>'place_hash'
   OR meta.expected_counties IS DISTINCT FROM (j->>'counties')::int OR meta.expected_places IS DISTINCT FROM (j->>'places')::int THEN
   RAISE EXCEPTION 'Reference snapshot differs; review before replacing' USING ERRCODE='23505'; END IF;
  RETURN public.gl_irs_county_status();
 END IF;
 IF meta.id IS NULL OR meta.county_hash IS DISTINCT FROM j->>'county_hash' OR meta.place_hash IS DISTINCT FROM j->>'place_hash' THEN RAISE EXCEPTION 'Reference snapshot not initialized' USING ERRCODE='22023'; END IF;
 IF meta.ready THEN RETURN public.gl_irs_county_status(); END IF;
 IF k IN ('counties','places') THEN
  IF jsonb_typeof(j->'rows') IS DISTINCT FROM 'array' OR jsonb_array_length(j->'rows') NOT BETWEEN 1 AND 500 THEN RAISE EXCEPTION 'Invalid reference batch' USING ERRCODE='22023'; END IF;
  FOR v IN SELECT value FROM jsonb_array_elements(j->'rows') LOOP
   IF coalesce(v->>'state','') NOT IN ('AL','AK','AZ','AR','CA','CO','CT','DE','FL','GA','HI','ID','IL','IN','IA','KS','KY','LA','ME','MD','MA','MI','MN','MS','MO','MT','NE','NV','NH','NJ','NM','NY','NC','ND','OH','OK','OR','PA','RI','SC','SD','TN','TX','UT','VT','VA','WA','WV','WI','WY','DC') THEN RAISE EXCEPTION 'Unsupported reference state' USING ERRCODE='22023'; END IF;
   IF k='counties' THEN
    INSERT INTO grantlattice.irs_counties(fips,state,name) VALUES(v->>'fips',v->>'state',v->>'name') ON CONFLICT DO NOTHING;
    IF NOT EXISTS(SELECT 1 FROM grantlattice.irs_counties c WHERE c.fips=v->>'fips' AND c.state=v->>'state' AND c.name=v->>'name') THEN RAISE EXCEPTION 'Conflicting county row' USING ERRCODE='23505'; END IF;
   ELSE
    INSERT INTO grantlattice.irs_place_counties(state,fips,place_id,city_key) VALUES(v->>'state',v->>'fips',v->>'place_id',grantlattice.irs_city_key(v->>'city')) ON CONFLICT DO NOTHING;
    IF NOT EXISTS(SELECT 1 FROM grantlattice.irs_place_counties p WHERE p.fips=v->>'fips' AND p.state=v->>'state' AND p.place_id=v->>'place_id' AND p.city_key=grantlattice.irs_city_key(v->>'city')) THEN RAISE EXCEPTION 'Conflicting place row' USING ERRCODE='23505'; END IF;
   END IF;
  END LOOP;
  SELECT count(*) INTO n FROM grantlattice.irs_counties; SELECT count(*) INTO m FROM grantlattice.irs_place_counties;
  IF n>meta.expected_counties OR m>meta.expected_places THEN RAISE EXCEPTION 'Reference cap exceeded' USING ERRCODE='54000'; END IF;
  RETURN jsonb_build_object('county_rows',n,'place_rows',m);
 ELSIF k='finalize' THEN
  IF (SELECT count(*) FROM grantlattice.irs_counties)<>meta.expected_counties OR (SELECT count(*) FROM grantlattice.irs_place_counties)<>meta.expected_places
   OR (SELECT count(DISTINCT state) FROM grantlattice.irs_counties)<>51 OR (SELECT count(DISTINCT state) FROM grantlattice.irs_place_counties)<>51 THEN RAISE EXCEPTION 'Incomplete national reference' USING ERRCODE='22023'; END IF;
  UPDATE grantlattice.irs_geo_reference SET ready=true,loaded_at=now() WHERE id;
  RETURN public.gl_irs_county_status();
 END IF;
 RAISE EXCEPTION 'Unknown reference action' USING ERRCODE='22023';
END $$;
CREATE FUNCTION public.gl_irs_counties(p_state text) RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
BEGIN
 PERFORM grantlattice.workspace_actor();
 IF NOT coalesce((SELECT ready FROM grantlattice.irs_geo_reference WHERE id),false) THEN RAISE EXCEPTION 'County reference is not ready' USING ERRCODE='55000'; END IF;
 IF NOT EXISTS(SELECT 1 FROM grantlattice.irs_counties WHERE state=p_state) THEN RAISE EXCEPTION 'Select a supported state' USING ERRCODE='22023'; END IF;
 RETURN jsonb_build_object('state',p_state,'vintage','2020 Census','counties',coalesce((SELECT jsonb_agg(jsonb_build_object('fips',fips,'name',name) ORDER BY name,fips) FROM grantlattice.irs_counties WHERE state=p_state),'[]'));
END $$;
CREATE FUNCTION public.gl_irs_county_search(p_state text,p_county text,p_city text,p_topic text,p_min numeric,p_offset integer) RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
DECLARE r jsonb;n int;county_name text;
BEGIN
 PERFORM grantlattice.workspace_actor();
 IF NOT coalesce((SELECT ready FROM grantlattice.irs_geo_reference WHERE id),false) THEN RAISE EXCEPTION 'County reference is not ready' USING ERRCODE='55000'; END IF;
 SELECT name INTO county_name FROM grantlattice.irs_counties WHERE fips=p_county AND state=p_state;
 IF county_name IS NULL OR NOT grantlattice.irs_valid_filter(p_state,p_city,p_topic,p_min) OR p_offset IS NULL OR p_offset NOT BETWEEN 0 AND 5000 THEN RAISE EXCEPTION 'Invalid county research filters' USING ERRCODE='22023'; END IF;
 WITH candidates AS (
  SELECT pc.city_key,array_agg(DISTINCT pc.fips ORDER BY pc.fips) AS county_fips FROM grantlattice.irs_place_counties pc WHERE pc.state=p_state GROUP BY pc.city_key
 ), eligible AS (
  SELECT a.*,c.county_fips FROM grantlattice.irs_awards a JOIN grantlattice.irs_current_filings f ON f.id=a.filing_id
   JOIN candidates c ON c.city_key=grantlattice.irs_city_key(a.city)
  WHERE a.state=p_state AND p_county=ANY(c.county_fips)
   AND (p_city='' OR c.city_key=grantlattice.irs_city_key(p_city)) AND (p_topic='' OR a.topic=p_topic) AND a.amount>=p_min
 ), matched AS (
  SELECT a.filing_id,count(*) AS match_count,sum(a.amount) AS match_amount,min(a.amount) AS min_award,max(a.amount) AS max_award,
   count(*) FILTER(WHERE cardinality(a.county_fips)>1) AS ambiguous_count,array_agg(DISTINCT a.topic ORDER BY a.topic) AS topics FROM eligible a GROUP BY a.filing_id
 ), page AS (
  SELECT m.*,f.ein,f.funder,f.tax_end,f.preselected,f.reported_paid,f.archive,f.member,f.xml_hash,f.rows_seen,f.rows_excluded,f.truncated,
   'https://apps.irs.gov/pub/epostcard/990/xml/'||left(f.archive,4)||'/'||f.archive AS source_url,
   (SELECT coalesce(jsonb_agg(to_jsonb(x)),'[]') FROM (SELECT a.recipient,a.city,a.state,a.topic,a.amount,cardinality(a.county_fips) AS candidate_count FROM eligible a WHERE a.filing_id=m.filing_id ORDER BY a.amount DESC,a.row_number LIMIT 5)x) AS examples
  FROM matched m JOIN grantlattice.irs_current_filings f ON f.id=m.filing_id ORDER BY m.match_count DESC,m.match_amount DESC,f.tax_end DESC,f.id LIMIT 30 OFFSET p_offset
 )
 SELECT (SELECT count(*) FROM matched),coalesce((SELECT jsonb_agg(to_jsonb(page) ORDER BY match_count DESC,match_amount DESC,tax_end DESC,ein,member) FROM page),'[]') INTO n,r;
 RETURN jsonb_build_object('total',n,'offset',p_offset,'records',r,'status',public.gl_irs_status(),'county',jsonb_build_object('fips',p_county,'name',county_name,'state',p_state,'vintage','2020 Census','method','Reported city to Census place; possible mailing county only'));
END $$;
REVOKE ALL ON FUNCTION grantlattice.irs_city_key(text),public.gl_irs_county_status(),public.gl_irs_county_worker(text,text),public.gl_irs_counties(text),public.gl_irs_county_search(text,text,text,text,numeric,integer) FROM PUBLIC,anon,authenticated,service_role;
GRANT EXECUTE ON FUNCTION public.gl_irs_county_status() TO anon,authenticated;
GRANT EXECUTE ON FUNCTION public.gl_irs_county_worker(text,text) TO anon;
GRANT EXECUTE ON FUNCTION public.gl_irs_counties(text),public.gl_irs_county_search(text,text,text,text,numeric,integer) TO authenticated;
NOTIFY pgrst,'reload schema';
COMMIT;
