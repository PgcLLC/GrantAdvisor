-- Ephemeral PostgreSQL only: extend the county/multi-location fixture for government QA.
ALTER TABLE grantlattice.opportunities ALTER COLUMN id SET DEFAULT gen_random_uuid();
ALTER TABLE grantlattice.opportunities ADD COLUMN external_id text,ADD COLUMN source_kind text,ADD COLUMN source_timezone text,ADD COLUMN status text,ADD COLUMN retrieved_at timestamptz;
CREATE TABLE grantlattice.opportunity_versions(opportunity_id uuid,version_hash text,retrieved_at timestamptz,source_url text,snapshot_json jsonb);
CREATE TABLE grantlattice.grants(id uuid DEFAULT gen_random_uuid(),tenant_id uuid,opportunity_id uuid,stage text,UNIQUE(tenant_id,opportunity_id));
CREATE TABLE grantlattice.irs_watch(tenant_id uuid,enabled boolean,state text,city text,topic text,min_amount numeric,changed_at timestamptz);
CREATE TABLE grantlattice.irs_alert_run(id boolean,last_run timestamptz,history_alerts int,deadline_alerts int,local_alerts int);
INSERT INTO grantlattice.irs_alert_run(id) VALUES(true);
CREATE TABLE cron.job(jobid bigint,jobname text,active boolean,schedule text);
CREATE TABLE cron.job_run_details(jobid bigint,runid bigint,start_time timestamptz,end_time timestamptz,status text);
INSERT INTO cron.job VALUES(1,'grantlattice-staging-multilocation-alerts',true,'25 13 * * *');
INSERT INTO cron.job_run_details VALUES(1,1,now()-interval '1 minute',now(),'succeeded');
INSERT INTO grantlattice.irs_counties(fips,state,name) VALUES
('12086','FL','Miami-Dade County'),('12011','FL','Broward County'),('12099','FL','Palm Beach County'),('06037','CA','Los Angeles County'),('17031','IL','Cook County'),('53033','WA','King County') ON CONFLICT DO NOTHING;
INSERT INTO grantlattice.irs_place_counties(state,fips,place_id,city_key) VALUES
('FL','12086','45000','miami'),('FL','12086','45100','miami beach'),('WA','53033','63000','seattle'),('CA','06037','44000','los angeles') ON CONFLICT DO NOTHING;
CREATE OR REPLACE FUNCTION grantlattice.local_status(p_mode text,p_start date,p_deadline date,p_reviewed date,p_today date) RETURNS text
LANGUAGE sql IMMUTABLE SET search_path='' AS $$
 SELECT CASE WHEN p_mode='closed' OR p_deadline<p_today THEN 'closed'
 WHEN p_mode='invitation' THEN 'invitation'
 WHEN p_reviewed<p_today-90 THEN 'verify'
 WHEN p_mode='window' AND p_start>p_today THEN 'upcoming'
 WHEN p_mode IN ('window','deadline') THEN 'open'
 WHEN p_mode='upcoming' AND (p_start IS NULL OR p_start>p_today) THEN 'upcoming'
 WHEN p_mode='upcoming' THEN 'verify' ELSE p_mode END
$$;
CREATE OR REPLACE FUNCTION grantlattice.irs_valid_filter(p_state text,p_city text,p_topic text,p_min numeric) RETURNS boolean LANGUAGE sql IMMUTABLE SET search_path='' AS $$
 SELECT coalesce(p_state IN ('','AL','AK','AZ','AR','CA','CO','CT','DE','FL','GA','HI','ID','IL','IN','IA','KS','KY','LA','ME','MD','MA','MI','MN','MS','MO','MT','NE','NV','NH','NJ','NM','NY','NC','ND','OH','OK','OR','PA','RI','SC','SD','TN','TX','UT','VT','VA','WA','WV','WI','WY','DC') AND length(p_city)<=100 AND p_city!~'[[:cntrl:]]' AND
 p_topic IN ('','education','health','housing','environment','community development','arts','workforce','research','food security','youth and families','general support','other / unspecified') AND p_min BETWEEN 0 AND 1000000000000,false)
$$;
