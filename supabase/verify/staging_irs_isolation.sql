-- All synthetic test records and alert state changes rolled back.
BEGIN;
INSERT INTO auth.users(id,aud,role,email,email_confirmed_at,created_at,updated_at) VALUES
 ('d7000000-0000-4000-8000-000000000001','authenticated','authenticated','gl-irs-owner@fixture.invalid',now(),now(),now()),
 ('d7000000-0000-4000-8000-000000000002','authenticated','authenticated','gl-irs-viewer@fixture.invalid',now(),now(),now());
INSERT INTO grantlattice.users(id,auth_user_id,email,name) VALUES
 ('a7000000-0000-4000-8000-000000000001','d7000000-0000-4000-8000-000000000001','gl-irs-owner@fixture.invalid','Fixture owner'),
 ('a7000000-0000-4000-8000-000000000002','d7000000-0000-4000-8000-000000000002','gl-irs-viewer@fixture.invalid','Fixture viewer');
INSERT INTO grantlattice.tenants(id,name,legal_type,geography,mission) VALUES
 ('b7000000-0000-4000-8000-000000000001','IRS fixture A','Nonprofit','US','Education'),
 ('b7000000-0000-4000-8000-000000000002','IRS fixture B','Nonprofit','US','Housing');
INSERT INTO grantlattice.memberships(tenant_id,user_id,role) VALUES
 ('b7000000-0000-4000-8000-000000000001','a7000000-0000-4000-8000-000000000001','owner'),
 ('b7000000-0000-4000-8000-000000000001','a7000000-0000-4000-8000-000000000002','viewer');
SET LOCAL ROLE authenticated;
SELECT set_config('request.jwt.claims','{"sub":"d7000000-0000-4000-8000-000000000001","role":"authenticated"}',true);
SELECT public.gl_irs_watch_set('b7000000-0000-4000-8000-000000000001','FL','Miami','education',1000,true,0);
RESET ROLE;
DO $$ DECLARE s bytea;p text;sig text;r jsonb;BEGIN
 SELECT secret INTO s FROM grantlattice.irs_ingest_key WHERE id;
 p:=jsonb_build_object('action','batch','issued',extract(epoch FROM now()),'archive','2025_TEOS_XML_99Z.zip','expected_cursor','','cursor','202599999999999999_public.xml','complete',true,'filings',jsonb_build_array(jsonb_build_object('id','202599999999999999','ein','999999999','funder','IRS fixture foundation','tax_end','2025-12-31','amended',false,'preselected',true,'reported_paid','15000','member','202599999999999999_public.xml','xml_hash',repeat('a',64),'rows_seen',1,'rows_excluded',0,'truncated',false,'awards',jsonb_build_array(jsonb_build_object('row_number',1,'recipient','IRS fixture nonprofit','city','Miami','state','FL','topic','education','amount','15000')))))::text;
 sig:=encode(extensions.hmac(convert_to(p,'UTF8'),s,'sha256'),'hex');
 BEGIN PERFORM public.gl_irs_worker(p,repeat('0',64));RAISE EXCEPTION 'Unsigned ingest allowed';EXCEPTION WHEN insufficient_privilege THEN NULL;END;
 r:=public.gl_irs_worker(p,sig);IF r->>'filings_added'<>'1' OR r->>'awards_added'<>'1' THEN RAISE EXCEPTION 'Fixture ingest failed';END IF;
 BEGIN PERFORM public.gl_irs_worker(p,sig);RAISE EXCEPTION 'Replay cursor accepted';EXCEPTION WHEN unique_violation THEN NULL;END;
 r:=grantlattice.irs_generate_alerts();IF (r->>'historical_alerts')::int<1 OR (r->>'local_alerts')::int<1 THEN RAISE EXCEPTION 'Historical/local alerts failed';END IF;
 r:=grantlattice.irs_generate_alerts();IF (r->>'historical_alerts')::int<>0 OR (r->>'local_alerts')::int<>0 THEN RAISE EXCEPTION 'Alert duplicate not prevented';END IF;
END $$;
SET LOCAL ROLE authenticated;
DO $$DECLARE r jsonb;BEGIN
 r:=public.gl_irs_search('FL','Miami','education',1000,0);
 IF NOT EXISTS(SELECT 1 FROM jsonb_array_elements(r->'records') f WHERE f->>'ein'='999999999' AND f->>'match_amount'='15000.00') THEN RAISE EXCEPTION 'Historical matching failed';END IF;
 r:=public.gl_irs_alerts('b7000000-0000-4000-8000-000000000001');IF NOT EXISTS(SELECT 1 FROM jsonb_array_elements(r->'history') f WHERE f->>'ein'='999999999') THEN RAISE EXCEPTION 'Tenant inbox failed';END IF;
 BEGIN PERFORM public.gl_irs_alerts('b7000000-0000-4000-8000-000000000002');RAISE EXCEPTION 'Cross-tenant alert read allowed';EXCEPTION WHEN insufficient_privilege THEN NULL;END;
 PERFORM set_config('request.jwt.claims','{"sub":"d7000000-0000-4000-8000-000000000002","role":"authenticated"}',true);
 BEGIN PERFORM public.gl_irs_watch_set('b7000000-0000-4000-8000-000000000001','FL','','education',0,true,1);RAISE EXCEPTION 'Viewer write allowed';EXCEPTION WHEN insufficient_privilege THEN NULL;END;
END $$;
RESET ROLE;
SET LOCAL ROLE anon;
DO $$ BEGIN BEGIN PERFORM public.gl_irs_search('','','',0,0);RAISE EXCEPTION 'Anonymous search allowed';EXCEPTION WHEN insufficient_privilege THEN NULL;END;END $$;
ROLLBACK;
SELECT 'PASS: signed ingest, replay rejection, historical matching, local/history alerts, deduplication, tenant and viewer isolation' AS result;
