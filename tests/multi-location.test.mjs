import test from 'node:test';
import assert from 'node:assert/strict';
import {createHandler} from '../api/deployment-status.js';
const id='12345678-1234-1234-1234-123456789012',tenant='12345678-1234-1234-1234-123456789014',profile='12345678-1234-1234-1234-123456789015';
const locations=[{state:'FL',kind:'city',value:'Miami'},{state:'FL',kind:'county',value:'12086'},{state:'CA',kind:'state',value:''}];
const env={VERCEL_TARGET_ENV:'staging',GRANTLATTICE_STAGING_AUTH:'1',SUPABASE_PUBLISHABLE_KEY:'sb_publishable_fixture',GL_STAGING_RUNTIME_KEY:'ab'.repeat(32)};
const headers={host:'fixture.vercel.app',origin:'https://fixture.vercel.app','x-grantlattice-request':'1','content-type':'application/json',cookie:'__Host-gl_staging_session=test.payload.signature'};
function fake(role='owner',platform=null){
 const calls=[];
 const request=async(url,opts)=>{
  const name=url.split('/').at(-1),data=JSON.parse(opts.body||'{}');calls.push({name,data});
  if(name==='user')return Response.json({id,email_confirmed_at:'2026-01-01'});
  if(name==='gl_session_context')return Response.json({id,auth_user_id:id,name:'Fixture',platform_role:platform,memberships:[{id:tenant,name:'Fixture org',role}]});
  if(name==='gl_multi_local_search'||name==='gl_multi_history_search'||name==='gl_multi_catalog_search')return Response.json({records:[],offset:data.p_offset,total:0});
  if(name==='gl_multi_watch_list')return Response.json({profiles:[],inbox:{history:[],deadlines:[]}});
  if(name==='gl_multi_watch_save')return Response.json({id:profile,saved:true});
  if(name==='gl_multi_watch_delete')return Response.json({deleted:true});
  throw Error('Unexpected request: '+name);
 };
 const handler=createHandler({env,request});
 const call=async(path,body,extra={})=>{let data;const res={setHeader(){},end(s){data=JSON.parse(s);}};await handler({method:'POST',url:'/api/v1/'+path,headers:{...headers,...extra},body},res);return {status:res.statusCode,data};};
 return {call,calls};
}
test('multi-location scope is sent once to the correct catalog or historical RPC',async()=>{
 const {call,calls}=fake();
 assert.equal((await call('multi-funding-search',{tenant_id:tenant,locations,source:'local',status:'actionable',topic:'education',min_amount:250,offset:30})).status,200);
 assert.deepEqual(calls.at(-1),{name:'gl_multi_local_search',data:{p_scopes:locations,p_topic:'education',p_min:250,p_offset:30,p_status:'actionable'}});
 assert.equal((await call('multi-funding-search',{locations,source:'history'})).status,200);
 assert.equal(calls.at(-1).name,'gl_multi_history_search');
});
test('malformed, duplicate and over-limit locations and cross-tenant searches are rejected',async()=>{
 const {call,calls}=fake();
 for(const rows of [[],[...locations,locations[0]],Array.from({length:13},()=>locations[0]),[{state:'',kind:'city',value:'Miami'}],[{state:'FL',kind:'county',value:'Miami'}],[{state:'FL',kind:'state',value:'Miami'}],[{state:'FL',kind:'city',value:'Miami',extra:1}]])assert.equal((await call('multi-funding-search',{locations:rows})).status,400);
 assert.equal((await call('multi-funding-search',{locations,tenant_id:id})).status,403);
 assert.equal(calls.some(x=>x.name==='gl_multi_local_search'),false);
});
test('only workspace owners/managers can save/delete; tenant reviewers can read inbox',async()=>{
 const settings={tenant_id:tenant,locations,revision:0,name:'East and west',cadence:'weekly',enabled:true};
 const {call,calls}=fake();
 assert.equal((await call('multi-watch-save',settings)).status,200);
 assert.deepEqual(calls.at(-1).data,{p_tenant:tenant,p_id:null,p_revision:0,p_name:'East and west',p_scopes:locations,p_topic:'',p_min:0,p_cadence:'weekly',p_enabled:true});
 assert.equal((await call('multi-watch-delete',{tenant_id:tenant,id:profile,revision:1})).status,200);
 assert.equal((await call('multi-watch-save',{...settings,cadence:'immediate'})).status,400);
 const viewer=fake('viewer');assert.equal((await viewer.call('multi-watch-list',{tenant_id:tenant})).status,200);
 assert.equal((await viewer.call('multi-watch-save',settings)).status,403);
 assert.equal((await viewer.call('multi-watch-delete',{tenant_id:tenant,id:profile,revision:1})).status,403);
 assert.equal((await viewer.call('multi-watch-list',{tenant_id:id})).status,403);
 assert.equal((await fake('owner','operator').call('multi-watch-list',{tenant_id:tenant})).status,403);
 assert.equal((await call('multi-watch-list',{tenant_id:tenant},{origin:'https://other.example'})).status,403);
 assert.equal((await call('multi-watch-list',{tenant_id:tenant},{cookie:''})).status,401);
});

test('government and combined searches use validated government-level and applicant filters',async()=>{
 const {call,calls}=fake();
 assert.equal((await call('multi-funding-search',{tenant_id:tenant,locations,source:'government',level:'Municipal government',applicant:'nonprofit',status:'actionable'})).status,200);
 assert.deepEqual(calls.at(-1),{name:'gl_multi_catalog_search',data:{p_scopes:locations,p_topic:'',p_min:0,p_offset:0,p_status:'actionable',p_source:'government',p_level:'Municipal government',p_applicant:'nonprofit'}});
 assert.equal((await call('multi-funding-search',{locations,source:'all'})).status,200);
 assert.equal(calls.at(-1).data.p_source,'all');
 for(const extra of [{source:'all',level:'County government'},{source:'government',level:'Federal'},{source:'government',applicant:'unrecognized'},{source:'history',applicant:'nonprofit'}])assert.equal((await call('multi-funding-search',{locations,...extra})).status,400);
});
