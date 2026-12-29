import {test} from 'node:test';
import assert from 'node:assert/strict';
import {createHmac} from 'node:crypto';
import {createHandler} from '../api/deployment-status.js';
const uid='12345678-1234-1234-1234-123456789012',id='12345678-1234-1234-1234-123456789013',tid='12345678-1234-1234-1234-123456789014',token='test.payload.signature';
const key='ab'.repeat(32),env={VERCEL_TARGET_ENV:'staging',GRANTLATTICE_STAGING_AUTH:'1',SUPABASE_PUBLISHABLE_KEY:'sb_publishable_test',GL_STAGING_RUNTIME_KEY:key};
const headers={host:'example.vercel.app',origin:'https://example.vercel.app','x-grantlattice-request':'1','content-type':'application/json',cookie:'__Host-gl_staging_session='+token};
const mac=v=>createHmac('sha256',Buffer.from(key,'hex')).update(v).digest('hex');
function fake(role='owner',platform=null,countyReady=true){
 const calls=[],objects=new Map(),reserved=new Map();let lastSave;
 const request=async(url,opts)=>{
  calls.push({url,opts});
  if(url.startsWith('https://api.grants.gov/')){
   assert.equal(opts.headers.Authorization,undefined);assert.equal(opts.headers.apikey,undefined);
   if(url.endsWith('/search2')){assert.ok(['education',''].includes(JSON.parse(opts.body).keyword));return Response.json({errorcode:0,data:{hitCount:1,oppHits:[{id:1234,title:'Education workforce training',agencyName:'Fixture',oppStatus:'posted',closeDate:'01/31/2027'}]}});}
   return Response.json({errorcode:0,data:{id:1234,synopsis:{synopsisDesc:'Education training for workforce',applicantTypes:[{description:'Nonprofits'}]}}});
  }
  if(url.includes('/storage/v1/object/')){
   assert.equal(opts.headers.Authorization,'Bearer '+token);
   const name=url.split('/grantlattice-staging-private/')[1];
   if(opts.method==='POST'){objects.set(name,Buffer.from(opts.body));return Response.json({Key:name});}
   return new Response(objects.get(name),{status:200});
  }
  if(url.endsWith('/auth/v1/user'))return Response.json({id:uid,email_confirmed_at:'2026-01-01'});
  if(url.endsWith('gl_session_context'))return Response.json({auth_user_id:uid,id,name:'Test user',platform_role:platform,memberships:[{id:tid,name:'Fixture',role}]});
  if(url.endsWith('gl_foundation_status'))return Response.json({status:'ok',version:'20261228000200'});
  if(url.endsWith('gl_workspace_status'))return Response.json({status:'ok',version:'20261228000300'});
  const data=JSON.parse(opts.body||'{}');
  if(url.endsWith('gl_pipeline_status')){assert.equal(data.p_mac,mac('grantlattice-health-v1'));return Response.json({status:'ok',version:'20261228000400'});}
  if(url.endsWith('gl_workspace_snapshot'))return Response.json({organization:{mission:'Education workforce training',legal_type:'Nonprofit'}});
  if(url.endsWith('gl_irs_status'))return Response.json({status:'ok',version:'20261228000700',filings:10,awards:20,states:4});
  if(url.endsWith('gl_irs_county_status'))return Response.json({status:countyReady?'ok':'pending',version:'20261228000800',counties:3143,places:33000,jurisdictions:51,vintage:'2020 Census'});
  if(url.endsWith('gl_irs_counties')){assert.deepEqual(data,{p_state:'FL'});return Response.json({state:'FL',counties:[{fips:'12086',name:'Miami-Dade County'}]});}
  if(url.endsWith('gl_irs_county_search')){assert.deepEqual(data,{p_state:'FL',p_county:'12086',p_city:'Miami',p_topic:'education',p_min:1000,p_offset:0});return Response.json({records:[{funder:'Fixture foundation',topics:['education'],ambiguous_count:1}],county:{fips:'12086',name:'Miami-Dade County'},total:1});}
  if(url.endsWith('gl_irs_search')){assert.deepEqual(data,{p_state:'FL',p_city:'Miami',p_topic:'education',p_min:1000,p_offset:0});return Response.json({records:[{funder:'Fixture foundation',topics:['education']}],total:1});}
  if(url.endsWith('gl_irs_watch_set')){assert.deepEqual(data,{p_tenant:tid,p_state:'FL',p_city:'Miami',p_topic:'education',p_min:1000,p_enabled:true,p_revision:0});return Response.json({saved:true});}
  if(url.endsWith('gl_irs_alerts'))return Response.json({watch:{enabled:false},history:[],deadlines:[]});
  if(url.endsWith('gl_local_funding_status'))return Response.json({status:'ok',version:'20261228000600',catalog_count:64,coverage_states:51});
  if(url.endsWith('gl_local_funding_search')){assert.deepEqual(data,{p_state:'FL',p_place:'Miami-Dade County',p_topic:'education',p_type:'Family foundation',p_status:'actionable'});return Response.json({catalog_count:64,coverage_states:51,records:[{id:uid,title:'Education workforce training',source_id:'local-philanthropy'}]});}
  if(url.endsWith('gl_save_local_grant')){assert.deepEqual(data,{p_tenant:tid,p_opportunity:uid});return Response.json({created:true,id:uid});}
  if(url.endsWith('gl_pipeline'))return Response.json({grants:[],documents:[],alerts:[]});
  if(url.endsWith('gl_transition_grant'))return Response.json({stage:data.p_stage});
  if(url.endsWith('gl_preview_document')){const v=reserved.get(data.p_version);return v?.mime==='text/plain'?Response.json({id:v.version,filename:v.filename,bytes:v.bytes,sha256:v.sha256}):Response.json({},{status:403});}
  assert.equal(data.p_mac,mac(data.p_payload));const p=JSON.parse(data.p_payload);assert.equal(p.actor,id);assert.equal(p.tenant,tid);
  if(url.endsWith('gl_save_grant')){lastSave=p;return Response.json({created:true});}
  if(url.endsWith('gl_reserve_document')){reserved.set(p.version,p);return Response.json({id:p.version});}
  if(url.endsWith('gl_finalize_document'))return Response.json({id:p.version,processing_status:reserved.get(p.version).mime==='text/plain'?'text_validated':'quarantined'});
  throw Error('Unexpected endpoint');
 };
 const handler=createHandler({env,request});
 const call=async(path,body,extra={})=>{let data;const res={setHeader(){},end(v){data=JSON.parse(v);}};await handler({url:'/api/v1/'+path,method:body?'POST':'GET',body,headers:{...headers,...extra}},res);return {status:res.statusCode,data};};
 return {call,calls,objects,lastSave:()=>lastSave};
}
test('pipeline health verifies runtime attestation and private bucket version',async()=>{const {call}=fake();const x=await call('health');assert.equal(x.data.workspaceAccess,'workspace-v2');assert.equal(x.data.schemaVersion,'20261228000400');});
test('live match uses private profile only locally; saving refetches and signs official data, not caller metadata',async()=>{const f=fake();const x=await f.call('funding-search',{tenant_id:tid,topic:'education',confirm_public:true});assert.equal(x.status,200);assert.ok(x.data.records[0].match.score>0);assert.ok(x.data.records[0].match.terms.includes('education'));assert.equal((await f.call('grant-save',{tenant_id:tid,topic:'education',external_id:'1234',title:'FORGED'})).status,200);assert.equal(f.lastSave().record.title,'Education workforce training');assert.equal((await f.call('grant-save',{tenant_id:tid,topic:'education',external_id:'5678'})).status,409);});
test('write routes deny viewer, consultant, operator and foreign tenant before privileged RPC or upload',async()=>{for(const f of [fake('viewer'),fake('owner','consultant'),fake('owner','operator')]){assert.equal((await f.call('grant-save',{tenant_id:tid,topic:'education',external_id:'1234'})).status,403);assert.equal((await f.call('document-upload',{tenant_id:tid})).status,403);}const f=fake();assert.equal((await f.call('pipeline',{tenant_id:uid})).status,403);assert.equal((await f.call('document-upload',{tenant_id:tid},{origin:'https://evil.invalid'})).status,403);});
test('document contents encrypted before upload and authenticated on preview; tampering fails closed',async()=>{const f=fake(),message='Synthetic confidential test';const x=await f.call('document-upload',{tenant_id:tid,filename:'fixture.txt',category:'Other',base64:Buffer.from(message).toString('base64')});assert.equal(x.status,200);assert.equal(x.data.processing_status,'text_validated');const [path,cipher]=[...f.objects][0];assert.equal(cipher.length,Buffer.byteLength(message)+28);assert.ok(!cipher.includes(Buffer.from(message)));assert.equal((await f.call('document-preview',{tenant_id:tid,version_id:x.data.id})).data.text,message);cipher[13]^=1;assert.equal((await f.call('document-preview',{tenant_id:tid,version_id:x.data.id})).status,503);});
test('PDF signature validated but quarantine prevents preview; malformed and oversized text rejected',async()=>{const f=fake();const send=(filename,bytes)=>f.call('document-upload',{tenant_id:tid,filename,category:'Other',base64:Buffer.from(bytes).toString('base64')});assert.equal((await send('wrong.pdf','not pdf')).status,400);assert.equal((await send('bad.txt',[255,0])).status,400);assert.equal((await send('large.txt','a'.repeat(262145))).status,400);const x=await send('test.pdf','%PDF-1.4 synthetic');assert.equal(x.data.processing_status,'quarantined');assert.equal((await f.call('document-preview',{tenant_id:tid,version_id:x.data.id})).status,403);});
test('local catalog uses verified RPC filters, private mission matching and identifier-only save',async()=>{const f=fake();const filters={state:'FL',place:'Miami-Dade County',topic:'education',type:'Family foundation',status:'actionable',tenant_id:tid};const x=await f.call('local-funding-search',filters);assert.equal(x.status,200);assert.ok(x.data.records[0].match.score>0);assert.equal((await f.call('local-funding-save',{tenant_id:tid,opportunity_id:uid,source_url:'https://evil.invalid'})).status,200);assert.ok(f.calls.every(c=>!c.url.includes('api.grants.gov')));assert.equal((await f.call('local-funding-search',{...filters,state:'ZZ'})).status,400);assert.equal((await f.call('local-funding-search',{...filters,tenant_id:uid})).status,403);assert.equal((await fake('viewer').call('local-funding-save',{tenant_id:tid,opportunity_id:uid})).status,403);assert.equal((await fake('owner','consultant').call('local-funding-save',{tenant_id:tid,opportunity_id:uid})).status,403);assert.equal((await f.call('health')).data.localFundingAccess,'catalog-v1');});
test('IRS research filters, historical-only private matching, watch and tenant authorization',async()=>{const f=fake();const filters={state:'FL',city:'Miami',topic:'education',min_amount:1000,tenant_id:tid};const r=await f.call('irs-search',filters);assert.equal(r.status,200);assert.ok(r.data.records[0].match.score>0);assert.equal((await f.call('irs-watch',{...filters,enabled:true,revision:0})).status,200);assert.equal((await f.call('irs-alerts',{tenant_id:tid})).status,200);assert.equal((await f.call('irs-watch',{...filters,enabled:true,revision:-1})).status,400);assert.equal((await f.call('irs-alerts',{tenant_id:uid})).status,403);assert.equal((await fake('viewer').call('irs-watch',{...filters,enabled:true,revision:0})).status,403);assert.equal((await fake('owner','consultant').call('irs-alerts',{tenant_id:tid})).status,403);assert.equal((await f.call('irs-search',{...filters,offset:-1})).status,400);assert.equal((await f.call('health')).data.philanthropyAccess,'irs-v1');assert.ok(f.calls.every(c=>!c.url.includes('api.grants.gov')));});

test('county directory is authenticated, historical filters preserve city/topic and tenant, and readiness is gated',async()=>{const f=fake();const filters={state:'FL',county:'12086',city:'Miami',topic:'education',min_amount:1000,tenant_id:tid};assert.equal((await f.call('health')).data.countyMatchingAccess,'census-2020-v1');assert.equal((await fake('owner',null,false).call('health')).data.countyMatchingAccess,undefined);assert.equal((await f.call('irs-counties',{state:'FL'})).data.counties[0].fips,'12086');assert.equal((await f.call('irs-counties',{state:'FL'},{cookie:''})).status,401);assert.equal((await f.call('irs-counties',{state:''})).status,400);const x=await f.call('irs-search',filters);assert.equal(x.status,200);assert.equal(x.data.county.name,'Miami-Dade County');assert.equal(x.data.records[0].ambiguous_count,1);assert.ok(x.data.records[0].match.score>0);assert.equal((await f.call('irs-search',{...filters,county:'not-a-fips'})).status,400);assert.equal((await f.call('irs-search',{...filters,state:''})).status,400);assert.equal((await f.call('irs-search',{...filters,tenant_id:uid})).status,403);assert.equal((await f.call('irs-watch',{...filters,enabled:true,revision:0})).status,400);});
