-- EPHEMERAL fixture only: extend county smoke-test schema with minimal watch/catalog tables.
CREATE TABLE grantlattice.tenants(id uuid PRIMARY KEY);
CREATE TABLE grantlattice.users(id uuid PRIMARY KEY);
CREATE TABLE grantlattice.memberships(tenant_id uuid, user_id uuid, role text);
CREATE TABLE grantlattice.audit_events(tenant_id uuid,actor_id uuid,action text,resource_id uuid);
CREATE FUNCTION grantlattice.require_member(p_tenant uuid,p_roles text[]) RETURNS grantlattice.users LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE u grantlattice.users;BEGIN SELECT a.* INTO u FROM grantlattice.users a JOIN grantlattice.memberships m ON a.id=m.user_id WHERE m.tenant_id=p_tenant AND m.role=ANY(p_roles) AND a.id::text=current_setting('fixture.actor',true); IF NOT FOUND THEN RAISE EXCEPTION 'Denied' USING ERRCODE='42501'; END IF; RETURN u; END $$;
CREATE TABLE grantlattice.opportunities(id uuid PRIMARY KEY,source_id text,source_url text,title text,funder text,geography text,amount numeric,currency text,deadline date,description text,sector text,applicant_type text);
CREATE TABLE grantlattice.local_funding_catalog(opportunity_id uuid PRIMARY KEY,funder_type text,access_mode text,areas jsonb,topics text[],eligibility text,window_note text,opens_on date,reviewed_on date);
CREATE TABLE grantlattice.funding_alerts(tenant_id uuid,opportunity_id uuid,kind text,message text,dedupe_key text,created_at timestamptz DEFAULT now(),UNIQUE(tenant_id,dedupe_key));
CREATE TABLE grantlattice.irs_alerts(tenant_id uuid,filing_id text,match_count int,match_amount numeric,UNIQUE(tenant_id,filing_id));
CREATE FUNCTION grantlattice.local_normalize(p_text text) RETURNS text LANGUAGE sql IMMUTABLE SET search_path='' AS $$ SELECT regexp_replace(regexp_replace(lower(btrim(coalesce(p_text,''))),'[[:space:]]+(county|parish)$','','i'),'[^a-z0-9]+','','g') $$;
CREATE FUNCTION grantlattice.local_status(p_mode text,p_start date,p_deadline date,p_reviewed date,p_today date) RETURNS text LANGUAGE sql IMMUTABLE SET search_path='' AS $$ SELECT CASE WHEN p_deadline<p_today THEN 'closed' WHEN p_reviewed<p_today-90 THEN 'verify' ELSE p_mode END $$;
CREATE FUNCTION public.gl_local_funding_status() RETURNS jsonb LANGUAGE sql AS $$ SELECT '{"status":"ok"}'::jsonb $$;
CREATE FUNCTION public.gl_irs_alerts(p_tenant uuid) RETURNS jsonb LANGUAGE sql SECURITY DEFINER SET search_path='' AS $$ SELECT '{"history":[],"deadlines":[]}'::jsonb $$;
CREATE SCHEMA cron;
CREATE FUNCTION cron.schedule(text,text,text) RETURNS int LANGUAGE sql AS $$ SELECT 1 $$;
-- Use the same state/topic validators as runtime (fixture county setup was deliberately permissive).
CREATE OR REPLACE FUNCTION grantlattice.irs_valid_filter(p_state text,p_city text,p_topic text,p_min numeric) RETURNS boolean LANGUAGE sql IMMUTABLE SET search_path='' AS $$ SELECT coalesce(p_state IN ('','FL','CA','NY') AND length(p_city)<=100 AND p_city!~'[[:cntrl:]]' AND p_topic IN ('','education','health') AND p_min BETWEEN 0 AND 1000000000000,false) $$;
INSERT INTO grantlattice.tenants VALUES('f0000000-0000-4000-8000-000000000001'),('f0000000-0000-4000-8000-000000000002');
INSERT INTO grantlattice.users VALUES('f1000000-0000-4000-8000-000000000001'),('f1000000-0000-4000-8000-000000000002');
INSERT INTO grantlattice.memberships VALUES('f0000000-0000-4000-8000-000000000001','f1000000-0000-4000-8000-000000000001','owner'),('f0000000-0000-4000-8000-000000000001','f1000000-0000-4000-8000-000000000002','viewer');
INSERT INTO grantlattice.opportunities VALUES('f2000000-0000-4000-8000-000000000001','local-philanthropy','https://example.test','Synthetic local opportunity','Fixture','FL and CA',500,'USD',current_date+20,'Fixture','education','Nonprofit');
INSERT INTO grantlattice.local_funding_catalog VALUES('f2000000-0000-4000-8000-000000000001','Family foundation','rolling','[{"state":"FL","label":"Miami-Dade County","aliases":["Miami","Miami-Dade"],"wide":false},{"state":"CA","label":"California","aliases":[],"wide":true}]',ARRAY['education'],'Test','Test',NULL,current_date);
