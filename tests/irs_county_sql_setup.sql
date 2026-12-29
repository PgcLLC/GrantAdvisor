-- Local ephemeral PostgreSQL only. Do not run this stub in Supabase.
CREATE ROLE anon NOLOGIN;
CREATE ROLE authenticated NOLOGIN;
CREATE ROLE service_role NOLOGIN;
CREATE SCHEMA grantlattice;
CREATE SCHEMA extensions;
CREATE EXTENSION pgcrypto WITH SCHEMA extensions;
CREATE TABLE grantlattice.irs_ingest_key(id bool PRIMARY KEY,secret bytea);
INSERT INTO grantlattice.irs_ingest_key VALUES(true,decode(repeat('ab',32),'hex'));
CREATE TABLE grantlattice.irs_filings(id text PRIMARY KEY,ein text,funder text,tax_end date,amended boolean DEFAULT false,preselected boolean,reported_paid numeric,archive text,member text,xml_hash text,rows_seen int,rows_excluded int,truncated bool,imported_at timestamptz DEFAULT now());
CREATE VIEW grantlattice.irs_current_filings AS SELECT DISTINCT ON(ein,tax_end) * FROM grantlattice.irs_filings ORDER BY ein,tax_end,amended DESC,id DESC;
CREATE TABLE grantlattice.irs_awards(filing_id text,row_number int,recipient text,city text,state text,topic text,amount numeric,PRIMARY KEY(filing_id,row_number));
CREATE FUNCTION grantlattice.workspace_actor() RETURNS int LANGUAGE sql AS $$ SELECT 1 $$;
CREATE FUNCTION grantlattice.irs_valid_filter(p_state text,p_city text,p_topic text,p_min numeric) RETURNS boolean LANGUAGE sql AS $$ SELECT p_state IS NOT NULL AND p_city IS NOT NULL AND p_topic IS NOT NULL AND p_min>=0 $$;
CREATE FUNCTION public.gl_irs_status() RETURNS jsonb LANGUAGE sql AS $$ SELECT '{"status":"ok","version":"20261228000700"}'::jsonb $$;
