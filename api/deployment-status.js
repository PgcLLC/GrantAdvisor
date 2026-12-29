// Staging-only, server-side Supabase identity gateway. Production remains closed.
// No service-role key, demo DB, user-supplied upstream URL, refresh token, or table CRUD.
import {createHmac,createHash,createCipheriv,createDecipheriv,randomBytes,randomUUID} from 'node:crypto';
const pipelineVersion='20261228000400';
const bucket='grantlattice-staging-private';
const pipelineRoutes=['pipeline','grant-save','grant-refresh','grant-transition','document-upload','document-preview'];
const origin='https://eslnhqlukedkrxcajowo.supabase.co';
const version='20261228000200';
const workspaceVersion='20261228000300';
const publicTopics=['','education','health','housing','environment','community development','arts','workforce','research'];
const localTopics=[...publicTopics,'food security','youth and families'];
const localStates=['',...'AL AK AZ AR CA CO CT DE FL GA HI ID IL IN IA KS KY LA ME MD MA MI MN MS MO MT NE NV NH NJ NM NY NC ND OH OK OR PA RI SC SD TN TX UT VT VA WA WV WI WY DC'.split(' ')];
const localTypes=['','Family foundation','Private philanthropy','Community foundation / donor funds'];
const localVersion='20261228000600';
const irsVersion='20261228000700';
const irsCountyVersion='20261228000800';
const multiFundingVersion='20261229000100';
const governmentFundingVersion='20261229000200';
const irsTopics=[...localTopics,'general support','other / unspecified'];
const cookie='__Host-gl_staging_session';
const closed={status:'unavailable',environment:'hosted-preview',database:'not-connected',code:'BACKEND_NOT_CONFIGURED',message:'The hosted frontend is available. Secure authentication and the database integration are not yet configured.'};
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const jwt=v=>typeof v==='string'&&v.length<=3500&&/^[\w-]+\.[\w-]+\.[\w-]+$/.test(v);
const failure=(status,code,message)=>Object.assign(Error(message),{status,code});
function multiLocations(rows){
  if(!Array.isArray(rows)||rows.length<1||rows.length>12)throw failure(400,'INVALID_REQUEST','Choose 1 to 12 locations.');
  const seen=new Set();
  return rows.map(x=>{
    if(!x||typeof x!=='object'||Array.isArray(x)||Object.keys(x).length!==3||!localStates.includes(x.state)||!x.state||!['state','city','county'].includes(x.kind)||typeof x.value!=='string'||x.value.length>100||/[\u0000-\u001f\u007f]/.test(x.value))throw failure(400,'INVALID_REQUEST','Choose valid state, city or county locations.');
    const value=x.value.trim();
    if((x.kind==='state'&&value!=='')||(x.kind==='city'&&(!value||!/[\p{L}\p{N}]/u.test(value)))||(x.kind==='county'&&!/^\d{5}$/.test(value)))throw failure(400,'INVALID_REQUEST','Choose a valid city or county.');
    const key=JSON.stringify([x.state,x.kind,value.toLowerCase()]);
    if(seen.has(key))throw failure(400,'INVALID_REQUEST','Remove duplicate locations.');
    seen.add(key);return {state:x.state,kind:x.kind,value};
  });
}
function clearCookie(res){res.setHeader('Set-Cookie',`${cookie}=; Path=/; HttpOnly; Secure; SameSite=Strict; Max-Age=0`);}
function readCookie(req){const matches=(req.headers?.cookie||'').split(';').map(s=>s.trim()).filter(s=>s.startsWith(cookie+'='));const v=matches.length===1?matches[0].slice(cookie.length+1):null;return jwt(v)?v:null;}
function route(req){const u=new URL(req.url||'/','https://grantlattice.invalid');return u.pathname.startsWith('/api/v1/')?u.pathname.slice(8):u.pathname==='/api/deployment-status'?u.searchParams.get('gl_route'):null;}
async function jsonBody(req,limit=4096){
  const h=req.headers||{};
  if(!String(h['content-type']||'').startsWith('application/json')||Number(h['content-length'])>limit)throw failure(400,'INVALID_REQUEST','Invalid request.');
  let data=req.body;
  if(data===undefined){let size=0;const chunks=[];for await(const b of req){size+=b.length;if(size>limit)throw failure(400,'INVALID_REQUEST','Invalid request.');chunks.push(b);}data=Buffer.concat(chunks).toString('utf8');}
  if(typeof data==='string'){try{data=JSON.parse(data);}catch{throw failure(400,'INVALID_REQUEST','Invalid request.');}}
  if(!data||typeof data!=='object'||Array.isArray(data)||Buffer.byteLength(JSON.stringify(data))>limit)throw failure(400,'INVALID_REQUEST','Invalid request.');
  return data;
}
export function createHandler({env=process.env,request=fetch}={}){
  const key=env.SUPABASE_PUBLISHABLE_KEY;
  const enabled=env.VERCEL_TARGET_ENV==='staging'&&env.GRANTLATTICE_STAGING_AUTH==='1'&&typeof key==='string'&&/^sb_publishable_[A-Za-z0-9_-]+$/.test(key);
  const runtimeKey=/^[0-9a-f]{64}$/.test(env.GL_STAGING_RUNTIME_KEY||'')?Buffer.from(env.GL_STAGING_RUNTIME_KEY,'hex'):null;
  const mac=value=>createHmac('sha256',runtimeKey).update(value).digest('hex');
  const documentKey=runtimeKey?createHmac('sha256',runtimeKey).update('grantlattice-staging-document-key-v1').digest():null;
  const signed=(action,user,tenant,payload)=>{const p_payload=JSON.stringify({action,actor:user.id,tenant,issued:Math.floor(Date.now()/1000),...payload});return {p_payload,p_mac:mac(p_payload)};};
  function member(user,tenant,roles){if(!uuid.test(tenant||'')||user.platform_role||!user.memberships.some(m=>m.id===tenant&&roles.includes(m.role)))throw failure(403,'ACCESS_DENIED','This operation is not authorized.');}
  async function storage(path,token,method='GET',body){return request(origin+'/storage/v1/object/'+path,{method,redirect:'error',signal:AbortSignal.timeout(12000),headers:{apikey:key,Authorization:'Bearer '+token,...(body?{'Content-Type':'application/octet-stream','x-upsert':'false'}:{})},...(body?{body}:{})});}
  async function upstream(path,{method='GET',token,data}={}){
    const response=await request(origin+path,{method,redirect:'error',signal:AbortSignal.timeout(9000),headers:{apikey:key,'Content-Type':'application/json',...(token?{Authorization:'Bearer '+token}:{})},...(data===undefined?{}:{body:JSON.stringify(data)})});
    if(!response.ok)return {ok:false,status:response.status};
    return {ok:true,data:response.status===204?null:await response.json()};
  }
  async function identity(token){
    if(!jwt(token))throw failure(401,'UNAUTHENTICATED','Sign in to continue.');
    const auth=await upstream('/auth/v1/user',{token});
    if(!auth.ok){if([401,403].includes(auth.status))throw failure(401,'UNAUTHENTICATED','Session expired or invalid. Sign in again.');throw failure(503,'AUTH_UNAVAILABLE','Authentication is temporarily unavailable.');}
    if(!uuid.test(auth.data?.id||'')||!auth.data?.email_confirmed_at)throw failure(403,'ACCESS_DENIED','A confirmed staging account is required.');
    const profile=await upstream('/rest/v1/rpc/gl_session_context',{method:'POST',token,data:{}});
    if(!profile.ok)throw failure(503,'AUTH_UNAVAILABLE','Workspace authorization is unavailable.');
    const p=profile.data;
    if(!p||p.auth_user_id!==auth.data.id||!uuid.test(p.id||'')||typeof p.name!=='string'||!Array.isArray(p.memberships)||!p.memberships.every(m=>uuid.test(m.id||'')&&typeof m.name==='string'&&['owner','manager','reviewer','viewer'].includes(m.role))||![null,'consultant','operator'].includes(p.platform_role))throw failure(403,'ACCESS_DENIED','This account has not been provisioned for staging.');
    if(!p.platform_role&&!p.memberships.length&&p.onboarding_allowed!==true)throw failure(403,'ACCESS_DENIED','No staging workspace is assigned.');
    return {id:p.id,name:p.name,platform_role:p.platform_role,memberships:p.memberships.map(({id,name,role})=>({id,name,role})),...(p.onboarding_allowed===true?{onboarding_allowed:true}:{})};
  }
  async function rpc(name,token,data){
    const result=await upstream('/rest/v1/rpc/'+name,{method:'POST',token,data});
    if(!result.ok){if(result.status===401)throw failure(401,'UNAUTHENTICATED','Sign in again.');if(result.status===403)throw failure(403,'ACCESS_DENIED','This operation is not authorized.');if(result.status===409)throw failure(409,'CONFLICT','The record already exists or changed. Reload and try again.');if(result.status===400)throw failure(400,'INVALID_REQUEST','Check your inputs and the current workflow state.');throw failure(503,'WORKFLOW_UNAVAILABLE','The workspace service is temporarily unavailable.');}
    return result.data;
  }
  async function searchFunding(topic,allStatuses=false){
    // Only approved generic public topics leave GrantLattice. Never forward cookies, keys or organization data.
    const response=await request('https://api.grants.gov/v1/api/search2',{method:'POST',redirect:'error',signal:AbortSignal.timeout(8000),headers:{'Content-Type':'application/json','Accept':'application/json'},body:JSON.stringify({rows:12,keyword:topic,oppStatuses:allStatuses?'posted|forecasted|closed|archived':'posted|forecasted',startRecordNum:0})});
    if(!response.ok||Number(response.headers.get('content-length'))>2_000_000||!response.body)throw failure(503,'SOURCE_UNAVAILABLE','Grants.gov is temporarily unavailable.');
    const reader=response.body.getReader(),chunks=[];let size=0;
    try{while(true){const {done,value}=await reader.read();if(done)break;size+=value.byteLength;if(size>2_000_000)throw failure(503,'SOURCE_UNAVAILABLE','The source response was too large.');chunks.push(Buffer.from(value));}}finally{await reader.cancel().catch(()=>{});}
    const raw=JSON.parse(Buffer.concat(chunks).toString('utf8'));
    if(Number(raw.errorcode)!==0||!Array.isArray(raw.data?.oppHits))throw failure(503,'SOURCE_UNAVAILABLE','Grants.gov did not return a valid result.');
    const clean=v=>String(v??'').replace(/[\u0000-\u001f]/g,' ').trim().slice(0,600);
    const date=v=>{const s=clean(v);const m=s.match(/^(\d{2})\/(\d{2})\/(\d{4})$/);const d=m?`${m[3]}-${m[1]}-${m[2]}`:/^\d{4}-\d{2}-\d{2}$/.test(s)?s:null;return d&&Number.isFinite(Date.parse(d+'T00:00:00Z'))&&new Date(d+'T00:00:00Z').toISOString().slice(0,10)===d?d:null;};
    const records=raw.data.oppHits.slice(0,12).filter(o=>/^\d{1,15}$/.test(String(o.id))&&clean(o.title)&&(allStatuses?['posted','forecasted','closed','archived']:['posted','forecasted']).includes(String(o.oppStatus).toLowerCase())).map(o=>({id:String(o.id),title:clean(o.title),funder:clean(o.agencyName||o.agencyCode)||'Agency not stated',number:clean(o.number),deadline:date(o.closeDate),status:String(o.oppStatus).toLowerCase(),source_url:'https://www.grants.gov/search-results-detail/'+o.id}));
    return {source:'Grants.gov',retrieved_at:new Date().toISOString(),total:Number.isSafeInteger(raw.data.hitCount)?raw.data.hitCount:null,records};
  }
  async function enrich(record){
    try{
      const r=await request('https://api.grants.gov/v1/api/fetchOpportunity',{method:'POST',redirect:'error',signal:AbortSignal.timeout(4500),headers:{'Content-Type':'application/json','Accept':'application/json'},body:JSON.stringify({opportunityId:Number(record.id)})});
      if(!r.ok||!r.body||Number(r.headers.get('content-length'))>2_000_000)return record;
      const reader=r.body.getReader(),chunks=[];let size=0;try{while(true){const v=await reader.read();if(v.done)break;size+=v.value.byteLength;if(size>2_000_000)return record;chunks.push(Buffer.from(v.value));}}finally{await reader.cancel().catch(()=>{});}
      const raw=JSON.parse(Buffer.concat(chunks).toString('utf8')),d=raw.data,s=d?.synopsis;
      if(Number(raw.errorcode)!==0||String(d?.id)!==record.id||!s)return record;
      const clean=(value,max)=>String(value??'').replace(/<[^>]*>/g,' ').replace(/[\u0000-\u001f]/g,' ').trim().slice(0,max);
      const labels=a=>Array.isArray(a)?a.map(x=>clean(x?.description,180)).filter(Boolean).join('; ').slice(0,1200):'';
      return {...record,sector:labels(s.fundingActivityCategories),applicant_type:labels(s.applicantTypes),description:clean(s.synopsisDesc,8000),detail_status:'Retrieved'};
    }catch{return record;}
  }
  function match(org,record){
    const words=s=>new Set(String(s||'').toLowerCase().match(/[a-z]{3,}/g)?.filter(x=>!['the','and','for','with','from','that','this','our','are','through','provide','support','program','organization','community'].includes(x))||[]);
    const mission=words(org.mission),source=words([record.title,record.sector,record.description].join(' ')),terms=[...mission].filter(x=>source.has(x)).slice(0,10);
    const score=mission.size?Math.round(100*terms.length/Math.min(Math.max(mission.size,4),10)):null;
    return {score:score===null?null:Math.min(100,score),terms,applicant_types:record.applicant_type||null,eligibility:'Not verified — check legal type, geography, restrictions and deadline with funder.'};
  }
  const transitions=['Evaluating','Pursuing','Drafting','Withdrawn'];
  const docTypes={'txt':'text/plain','pdf':'application/pdf','docx':'application/vnd.openxmlformats-officedocument.wordprocessingml.document'};
  const aad=(tenant,version,sha)=>Buffer.from(tenant+':'+version+':'+sha);
  async function handlePipeline(path,user,token,data){
    const tenant=data.tenant_id;
    if(!runtimeKey)throw failure(503,'PIPELINE_UNAVAILABLE','Staging pipeline configuration is incomplete.');
    member(user,tenant,path==='pipeline'?['owner','manager','reviewer','viewer']:path==='document-preview'?['owner','manager','reviewer']:['owner','manager']);
    if(path==='pipeline'){
      const snap=await rpc('gl_pipeline',token,{p_tenant:tenant});
      const org=(await rpc('gl_workspace_snapshot',token,{p_tenant_id:tenant})).organization;
      return {...snap,grants:snap.grants.map(g=>({...g,match:match(org,g)}))};
    }
    if(path==='grant-transition'){
      if(!uuid.test(data.grant_id||'')||!Number.isSafeInteger(data.revision)||data.revision<1||!transitions.includes(data.stage))throw failure(400,'INVALID_REQUEST','Invalid grant transition.');
      return rpc('gl_transition_grant',token,{p_tenant:tenant,p_grant:data.grant_id,p_revision:data.revision,p_stage:data.stage});
    }
    if(path==='grant-save'||path==='grant-refresh'){
      let topic=data.topic,id=data.external_id,refresh=path==='grant-refresh';
      if(refresh){
        const pipeline=await rpc('gl_pipeline',token,{p_tenant:tenant});
        const g=pipeline.grants.find(x=>x.id===data.grant_id);
        if(!g)throw failure(403,'ACCESS_DENIED','Grant is not assigned.');
        topic=g.discovery_topic;id=g.external_id;
      }
      if(!publicTopics.includes(topic)||!/^\d{1,15}$/.test(id||''))throw failure(400,'INVALID_REQUEST','Choose an official search result.');
      const found=(await searchFunding(topic,refresh)).records.find(o=>o.id===id);
      if(!found)throw failure(409,'SOURCE_CHANGED','The opportunity was not returned by the current source search. Existing saved information is unchanged; check the official link.');
      const record=await enrich(found);
      return rpc('gl_save_grant',token,signed('grant.save',user,tenant,{topic,record,refresh}));
    }
    if(path==='document-upload'){
      const {filename,category,base64}=data,ext=typeof filename==='string'?filename.split('.').pop().toLowerCase():'';
      if(typeof filename!=='string'||filename.length<1||filename.length>180||/[\x00-\x1f\x7f/\\]/.test(filename)||!docTypes[ext]||!['Organization','Financial','Program','Governance','Other'].includes(category)||typeof base64!=='string'||base64.length>2796204||!/^[A-Za-z0-9+/]+={0,2}$/.test(base64))throw failure(400,'INVALID_REQUEST','Choose a TXT, PDF or DOCX file under 2 MB and a category.');
      const bytes=Buffer.from(base64,'base64');
      if(!bytes.length||bytes.length>2097152||bytes.toString('base64')!==base64)throw failure(400,'INVALID_REQUEST','Invalid file or file exceeds 2 MB.');
      if(ext==='txt'){let t;try{t=new TextDecoder('utf-8',{fatal:true}).decode(bytes);}catch{throw failure(400,'INVALID_REQUEST','TXT files must use UTF-8.');}if(bytes.length>262144||/[\x00-\x08\x0b\x0c\x0e-\x1f\x7f]/.test(t))throw failure(400,'INVALID_REQUEST','TXT files must be plain UTF-8 text under 256 KB.');}
      if(ext==='pdf'&&bytes.subarray(0,5).toString()!=='%PDF-'||ext==='docx'&&!bytes.subarray(0,4).equals(Buffer.from([80,75,3,4])))throw failure(400,'INVALID_REQUEST','File signature does not match its extension.');
      const document=randomUUID(),version=randomUUID(),sha256=createHash('sha256').update(bytes).digest('hex');
      const iv=randomBytes(12),cipher=createCipheriv('aes-256-gcm',documentKey,iv);cipher.setAAD(aad(tenant,version,sha256));
      const encrypted=Buffer.concat([iv,cipher.update(bytes),cipher.final(),cipher.getAuthTag()]);
      await rpc('gl_reserve_document',token,signed('document.reserve',user,tenant,{document,version,filename,category,mime:docTypes[ext],bytes:bytes.length,sha256}));
      const uploaded=await storage(bucket+'/'+tenant+'/'+version+'.enc',token,'POST',encrypted);
      if(!uploaded.ok)throw failure(503,'UPLOAD_NOT_COMPLETED','Private upload failed; no document is available. Retry after five minutes.');
      return rpc('gl_finalize_document',token,signed('document.finalize',user,tenant,{version}));
    }
    if(path==='document-preview'){
      if(!uuid.test(data.version_id||''))throw failure(400,'INVALID_REQUEST','Invalid document.');
      const v=await rpc('gl_preview_document',token,{p_tenant:tenant,p_version:data.version_id});
      if(v.id!==data.version_id||!Number.isSafeInteger(v.bytes)||v.bytes<1||v.bytes>262144||!/^[0-9a-f]{64}$/.test(v.sha256))throw failure(503,'DOCUMENT_UNAVAILABLE','Document metadata invalid.');
      const response=await storage('authenticated/'+bucket+'/'+tenant+'/'+v.id+'.enc',token);
      if(!response.ok||!response.body||Number(response.headers.get('content-length'))>v.bytes+28)throw failure(503,'DOCUMENT_UNAVAILABLE','Document preview unavailable.');
      const reader=response.body.getReader(),parts=[];let total=0;try{while(true){const part=await reader.read();if(part.done)break;total+=part.value.byteLength;if(total>v.bytes+28)throw Error('Oversized ciphertext');parts.push(Buffer.from(part.value));}}finally{await reader.cancel().catch(()=>{});}
      const enc=Buffer.concat(parts);if(enc.length!==v.bytes+28)throw Error('Invalid ciphertext');
      const decipher=createDecipheriv('aes-256-gcm',documentKey,enc.subarray(0,12));decipher.setAAD(aad(tenant,v.id,v.sha256));decipher.setAuthTag(enc.subarray(-16));
      const plain=Buffer.concat([decipher.update(enc.subarray(12,-16)),decipher.final()]);if(createHash('sha256').update(plain).digest('hex')!==v.sha256)throw Error('Invalid digest');
      return {filename:v.filename,text:new TextDecoder('utf-8',{fatal:true}).decode(plain)};
    }
  }
  return async function handler(req,res){
    res.setHeader('Content-Type','application/json; charset=utf-8');res.setHeader('Cache-Control','no-store');res.setHeader('X-Content-Type-Options','nosniff');
    const send=(status,body)=>{res.statusCode=status;res.end(JSON.stringify(body));};
    if(!enabled)return send(503,closed);
    try{
      const path=route(req),method=req.method;
      if(path==='health'&&method==='GET'){
        const health=await upstream('/rest/v1/rpc/gl_foundation_status',{method:'POST',data:{}});
        if(!health.ok||health.data?.status!=='ok'||health.data?.version!==version)throw failure(503,'DATABASE_UNAVAILABLE','Staging database verification failed.');
        const workspace=await upstream('/rest/v1/rpc/gl_workspace_status',{method:'POST',data:{}});
        const ready=workspace.ok&&workspace.data?.status==='ok'&&workspace.data?.version===workspaceVersion;
        let pipeline=false;
        if(ready&&runtimeKey){const p=await upstream('/rest/v1/rpc/gl_pipeline_status',{method:'POST',data:{p_mac:mac('grantlattice-health-v1')}});pipeline=p.ok&&p.data?.version===pipelineVersion&&p.data?.status==='ok';}
        let local={};
        if(pipeline){try{const p=await upstream('/rest/v1/rpc/gl_local_funding_status',{method:'POST',data:{}});if(p.ok&&p.data?.status==='ok'&&p.data.version===localVersion&&Number.isInteger(p.data.catalog_count)&&p.data.catalog_count>0&&p.data.coverage_states===51)local={localFundingAccess:'catalog-v1',localFundingVersion:localVersion,localFundingCoverage:{records:p.data.catalog_count,jurisdictions:p.data.coverage_states}};}catch{ /* Optional catalog remains disabled until migrated. */ }}
        let philanthropy={};
        if(local.localFundingAccess){try{const p=await upstream('/rest/v1/rpc/gl_irs_status',{method:'POST',data:{}});if(p.ok&&p.data?.version===irsVersion&&p.data.status==='ok')philanthropy={philanthropyAccess:'irs-v1',philanthropyVersion:irsVersion,philanthropyCoverage:{filings:p.data.filings,awards:p.data.awards,states:p.data.states,last_import:p.data.last_import,last_alert_run:p.data.last_alert_run}};}catch{ /* optional until migrated */ }}
        let counties={};
        if(philanthropy.philanthropyAccess){try{const p=await upstream('/rest/v1/rpc/gl_irs_county_status',{method:'POST',data:{}});if(p.ok&&p.data?.version===irsCountyVersion&&p.data.status==='ok'&&p.data.jurisdictions===51&&p.data.counties>=3000&&p.data.places>=30000)counties={countyMatchingAccess:'census-2020-v1',countyMatchingCoverage:{vintage:p.data.vintage,counties:p.data.counties,places:p.data.places,jurisdictions:p.data.jurisdictions}};}catch{ /* Existing city search remains available. */ }}
        let multi={};
        if(philanthropy.philanthropyAccess){try{const p=await upstream('/rest/v1/rpc/gl_multi_funding_status',{method:'POST',data:{}});if(p.ok&&p.data?.version===multiFundingVersion&&p.data.status==='ok')multi={multiFundingAccess:'portfolios-v1',multiFundingCountyReady:p.data.county_ready===true};}catch{/* New feature remains unavailable until migrated. */}}
        let government={};
        if(multi.multiFundingAccess){try{const p=await upstream('/rest/v1/rpc/gl_funding_intelligence_status',{method:'POST',data:{}});if(p.ok&&p.data?.version===governmentFundingVersion&&p.data.status==='ok'&&Number.isInteger(p.data.records)&&p.data.records>0)government={fundingIntelligenceAccess:'government-v1',fundingIntelligenceCoverage:p.data};}catch{/* Optional until migrated. */}}
        return send(200,{status:'ok',environment:'staging-identity',database:'supabase',schemaVersion:pipeline?pipelineVersion:ready?workspaceVersion:version,auth:'invitation-only',workspaceAccess:pipeline?'workspace-v2':ready?'workspace-v1':'identity-only',...local,...philanthropy,...counties,...multi,...government});
      }
      if(method==='POST'){
        const h=req.headers||{};
        if(!h.host||h.origin!==`https://${h.host}`||h['x-grantlattice-request']!=='1')throw failure(403,'ORIGIN_DENIED','Cross-origin requests denied.');
      }
      if(path==='login'&&method==='POST'){
        const data=await jsonBody(req),email=typeof data.email==='string'?data.email.trim():null,password=data.password;
        if(!email||email.length>254||!email.includes('@')||typeof password!=='string'||!password||password.length>1024)throw failure(400,'INVALID_REQUEST','Enter your email and password.');
        const login=await upstream('/auth/v1/token?grant_type=password',{method:'POST',data:{email,password}});
        if(!login.ok){if(login.status===429)throw failure(429,'RATE_LIMIT','Too many attempts. Try again later.');if(login.status<500)throw failure(401,'UNAUTHENTICATED','Sign-in failed. Confirm your credentials and staging invitation.');throw failure(503,'AUTH_UNAVAILABLE','Authentication is temporarily unavailable.');}
        const token=login.data?.access_token,expiry=Number(login.data?.expires_in);
        if(!jwt(token)||!Number.isFinite(expiry)||expiry<=0)throw failure(503,'AUTH_UNAVAILABLE','Authentication is temporarily unavailable.');
        const user=await identity(token);
        res.setHeader('Set-Cookie',`${cookie}=${token}; Path=/; HttpOnly; Secure; SameSite=Strict; Max-Age=${Math.min(Math.floor(expiry),3600)}`);
        return send(200,user);
      }
      if(path==='activate'&&method==='POST'){
        const data=await jsonBody(req),token=data.access_token,password=data.password;
        if(!jwt(token)||typeof password!=='string'||password.length<12||Buffer.byteLength(password,'utf8')>72)throw failure(400,'INVALID_REQUEST','Use a valid invitation and a password of at least 12 characters and at most 72 UTF-8 bytes.');
        // Verify the signed, confirmed identity and its staging role before changing
        // that identity's own password. Never accept a caller-supplied user ID.
        await identity(token);
        const updated=await upstream('/auth/v1/user',{method:'PUT',token,data:{password}});
        if(!updated.ok){if(updated.status===429)throw failure(429,'RATE_LIMIT','Too many attempts. Try again later.');if(updated.status===401||updated.status===403)throw failure(401,'INVITATION_EXPIRED','This session is no longer valid. Request a new invitation.');if(updated.status<500)throw failure(400,'PASSWORD_REJECTED','The password was not accepted. Choose a different password, or request a fresh invitation.');throw failure(503,'AUTH_UNAVAILABLE','Authentication is temporarily unavailable.');}
        clearCookie(res);
        // Return to password sign-in; never persist the invitation's access or refresh tokens.
        try{await upstream('/auth/v1/logout?scope=local',{method:'POST',token});}catch{/* The short-lived access token expires normally. */}
        return send(200,{ok:true});
      }
      if(path==='me'&&method==='GET')return send(200,await identity(readCookie(req)));
      if(pipelineRoutes.includes(path)&&method==='POST'){const token=readCookie(req),user=await identity(token),data=await jsonBody(req,path==='document-upload'?2800000:4096);return send(200,await handlePipeline(path,user,token,data));}
      if(['multi-funding-search','multi-watch-list','multi-watch-save','multi-watch-delete'].includes(path)&&method==='POST'){
        const token=readCookie(req),user=await identity(token),data=await jsonBody(req);
        if(!runtimeKey)throw failure(503,'PIPELINE_UNAVAILABLE','Staging funding configuration is incomplete.');
        const tenant=data.tenant_id;
        if(path==='multi-watch-list'){
          member(user,tenant,['owner','manager','reviewer','viewer']);
          return send(200,await rpc('gl_multi_watch_list',token,{p_tenant:tenant}));
        }
        if(path==='multi-watch-delete'){
          member(user,tenant,['owner','manager']);
          if(!uuid.test(data.id||'')||!Number.isSafeInteger(data.revision)||data.revision<1)throw failure(400,'INVALID_REQUEST','Choose an existing portfolio.');
          return send(200,await rpc('gl_multi_watch_delete',token,{p_tenant:tenant,p_id:data.id,p_revision:data.revision}));
        }
        const {topic='',min_amount=0,offset=0,status='',source='local'}=data;
        if(!irsTopics.includes(topic)||typeof min_amount!=='number'||!Number.isFinite(min_amount)||min_amount<0||min_amount>1e12||!Number.isSafeInteger(offset)||offset<0||offset>5000)throw failure(400,'INVALID_REQUEST','Choose valid funding filters.');
        const scopes=multiLocations(data.locations);
        if(path==='multi-watch-save'){
          member(user,tenant,['owner','manager']);
          if((data.id!=null&&!uuid.test(data.id))||typeof data.name!=='string'||!data.name.trim()||data.name.length>80||/[\u0000-\u001f\u007f]/.test(data.name)||!Number.isSafeInteger(data.revision)||data.revision<0||!['daily','weekly'].includes(data.cadence)||typeof data.enabled!=='boolean')throw failure(400,'INVALID_REQUEST','Choose valid portfolio settings.');
          return send(200,await rpc('gl_multi_watch_save',token,{p_tenant:tenant,p_id:data.id??null,p_revision:data.revision,p_name:data.name.trim(),p_scopes:scopes,p_topic:topic,p_min:min_amount,p_cadence:data.cadence,p_enabled:data.enabled}));
        }
        if(!user.platform_role&&!user.memberships.length)throw failure(403,'ACCESS_DENIED','Create your authorized workspace first.');
        if(tenant!=null)member(user,tenant,['owner','manager','reviewer','viewer']);
        const {level='',applicant=''}=data;
        if(!['local','government','all','history'].includes(source)||!['','actionable','upcoming','research'].includes(status)||!['','State government','County government','Municipal government'].includes(level)||(source!=='government'&&level!=='')||!['','nonprofit','government','education','business','individual','other'].includes(applicant)||(source==='history'&&applicant!==''))throw failure(400,'INVALID_REQUEST','Choose a valid funding source.');
        const args={p_scopes:scopes,p_topic:topic,p_min:min_amount,p_offset:offset};
        const result=source==='history'?await rpc('gl_multi_history_search',token,args):source==='local'&&!applicant?await rpc('gl_multi_local_search',token,{...args,p_status:status}):await rpc('gl_multi_catalog_search',token,{...args,p_status:status,p_source:source,p_level:level,p_applicant:applicant});
        return send(200,result);
      }
      if(['irs-search','irs-alerts','irs-watch','irs-counties'].includes(path)&&method==='POST'){
        const token=readCookie(req),user=await identity(token),data=await jsonBody(req);
        if(!runtimeKey)throw failure(503,'PIPELINE_UNAVAILABLE','Staging philanthropy configuration is incomplete.');
        if(path==='irs-alerts'){
          member(user,data.tenant_id,['owner','manager','reviewer','viewer']);
          return send(200,await rpc('gl_irs_alerts',token,{p_tenant:data.tenant_id}));
        }
        if(path==='irs-counties'){
          if(!user.platform_role&&!user.memberships.length)throw failure(403,'ACCESS_DENIED','Create your authorized workspace first.');
          if(!localStates.includes(data.state)||!data.state)throw failure(400,'INVALID_REQUEST','Choose a state for county matching.');
          return send(200,await rpc('gl_irs_counties',token,{p_state:data.state}));
        }
        const {state='',city='',county='',topic='',min_amount=0,offset=0,tenant_id}=data;
        if(typeof county!=='string'||(county!==''&&(!state||!/^\d{5}$/.test(county)||path!=='irs-search')))throw failure(400,'INVALID_REQUEST','Choose a county within the selected state.');
        if(!localStates.includes(state)||typeof city!=='string'||city.length>100||/[\u0000-\u001f\u007f]/.test(city)||!irsTopics.includes(topic)||typeof min_amount!=='number'||!Number.isFinite(min_amount)||min_amount<0||min_amount>1e12||!Number.isSafeInteger(offset)||offset<0||offset>5000)throw failure(400,'INVALID_REQUEST','Choose valid historical funding filters.');
        if(path==='irs-watch'){
          member(user,tenant_id,['owner','manager']);
          if(typeof data.enabled!=='boolean'||!Number.isSafeInteger(data.revision)||data.revision<0||(data.enabled&&!state&&!city.trim()&&!topic))throw failure(400,'INVALID_REQUEST','Choose a location or topic before enabling alerts.');
          return send(200,await rpc('gl_irs_watch_set',token,{p_tenant:tenant_id,p_state:state,p_city:city.trim(),p_topic:topic,p_min:min_amount,p_enabled:data.enabled,p_revision:data.revision}));
        }
        if(!user.platform_role&&!user.memberships.length)throw failure(403,'ACCESS_DENIED','Create your authorized workspace first.');
        if(tenant_id!==undefined&&tenant_id!==null)member(user,tenant_id,['owner','manager','reviewer','viewer']);
        const result=county?await rpc('gl_irs_county_search',token,{p_state:state,p_county:county,p_city:city.trim(),p_topic:topic,p_min:min_amount,p_offset:offset}):await rpc('gl_irs_search',token,{p_state:state,p_city:city.trim(),p_topic:topic,p_min:min_amount,p_offset:offset});
        if(tenant_id){const org=(await rpc('gl_workspace_snapshot',token,{p_tenant_id:tenant_id})).organization;return send(200,{...result,records:result.records.map(o=>({...o,match:match(org,{sector:o.topics.join(' '),description:''})}))});}
        return send(200,result);
      }
      if(['local-funding-search','local-funding-save'].includes(path)&&method==='POST'){
        const token=readCookie(req),user=await identity(token),data=await jsonBody(req);
        if(!runtimeKey)throw failure(503,'PIPELINE_UNAVAILABLE','Staging catalog configuration is incomplete.');
        if(path==='local-funding-save'){
          member(user,data.tenant_id,['owner','manager']);
          if(!uuid.test(data.opportunity_id||''))throw failure(400,'INVALID_REQUEST','Choose a catalog record.');
          return send(200,await rpc('gl_save_local_grant',token,{p_tenant:data.tenant_id,p_opportunity:data.opportunity_id}));
        }
        if(!user.platform_role&&!user.memberships.length)throw failure(403,'ACCESS_DENIED','Create your authorized workspace first.');
        const {state='',place='',topic='',type='',status='',tenant_id}=data;
        if(!localStates.includes(state)||typeof place!=='string'||place.length>80||/[\u0000-\u001f\u007f]/.test(place)||!localTopics.includes(topic)||!localTypes.includes(type)||!['','actionable','upcoming','research'].includes(status))throw failure(400,'INVALID_REQUEST','Choose valid catalog filters.');
        if(tenant_id!==undefined&&tenant_id!==null)member(user,tenant_id,['owner','manager','reviewer','viewer']);
        const result=await rpc('gl_local_funding_search',token,{p_state:state,p_place:place.trim(),p_topic:topic,p_type:type,p_status:status});
        if(tenant_id){const org=(await rpc('gl_workspace_snapshot',token,{p_tenant_id:tenant_id})).organization;return send(200,{...result,records:result.records.map(o=>({...o,match:match(org,o)}))});}
        return send(200,result);
      }
      if(['workspace','create-workspace','consulting-request','consulting-transition','funding-search'].includes(path)&&method==='POST'){
        const token=readCookie(req),user=await identity(token),data=await jsonBody(req);
        if(path==='workspace'){
          const tenant=data.tenant_id??null;if(tenant!==null&&!uuid.test(tenant))throw failure(400,'INVALID_REQUEST','Invalid workspace.');
          if(tenant!==null&&(user.platform_role||!user.memberships.some(m=>m.id===tenant)))throw failure(403,'ACCESS_DENIED','This workspace is not assigned.');
          return send(200,await rpc('gl_workspace_snapshot',token,{p_tenant_id:tenant}));
        }
        if(path==='create-workspace'){
          if(user.platform_role||user.onboarding_allowed!==true||user.memberships.length)throw failure(403,'ACCESS_DENIED','Onboarding is not authorized.');
          const {name,legal_type,geography,mission}=data;
          if(![name,legal_type,geography,mission].every(v=>typeof v==='string')||name.length>120||geography.length>120||mission.length>500)throw failure(400,'INVALID_REQUEST','Invalid organization profile.');
          return send(200,await rpc('gl_create_workspace',token,{p_name:name,p_legal_type:legal_type,p_geography:geography,p_mission:mission}));
        }
        if(path==='consulting-request'){
          const {tenant_id,consultant_id,service,consent}=data;
          if(!uuid.test(tenant_id||'')||!uuid.test(consultant_id||'')||!['Funding strategy','Proposal review','Governance assessment','Post-award support'].includes(service)||consent!==true)throw failure(400,'INVALID_REQUEST','Choose a service and explicitly confirm limited sharing.');
          if(user.platform_role||!user.memberships.some(m=>m.id===tenant_id&&['owner','manager'].includes(m.role)))throw failure(403,'ACCESS_DENIED','This operation is not authorized.');
          return send(200,await rpc('gl_request_consulting',token,{p_tenant_id:tenant_id,p_consultant_id:consultant_id,p_service:service,p_consent:true}));
        }
        if(path==='consulting-transition'){
          const {case_id,revision,status}=data;
          if(!uuid.test(case_id||'')||!Number.isSafeInteger(revision)||revision<1||!['Triaged','Qualified','Declined','Cancelled'].includes(status))throw failure(400,'INVALID_REQUEST','Invalid request transition.');
          if(user.platform_role==='operator'||(user.platform_role==='consultant'?status==='Cancelled':status!=='Cancelled'))throw failure(403,'ACCESS_DENIED','This transition is not authorized.');
          return send(200,await rpc('gl_transition_consulting',token,{p_case_id:case_id,p_revision:revision,p_status:status}));
        }
        if(!publicTopics.includes(data.topic)||data.confirm_public!==true)throw failure(400,'INVALID_REQUEST','Choose an approved public topic.');
        if(!user.platform_role&&!user.memberships.length)throw failure(403,'ACCESS_DENIED','Create your authorized workspace first.');
        if(runtimeKey&&data.tenant_id!==undefined&&data.tenant_id!==null){
          member(user,data.tenant_id,['owner','manager','reviewer','viewer']);
          const org=(await rpc('gl_workspace_snapshot',token,{p_tenant_id:data.tenant_id})).organization;
          const result=await searchFunding(data.topic);
          const records=await Promise.all(result.records.map((o,i)=>i<4?enrich(o):o));
          return send(200,{...result,records:records.map(o=>({...o,match:match(org,o)})).sort((a,b)=>(b.match.score??-1)-(a.match.score??-1))});
        }
        return send(200,await searchFunding(data.topic));
      }
      if(path==='logout'&&method==='POST'){
        const token=readCookie(req);clearCookie(res);
        if(token){try{await upstream('/auth/v1/logout?scope=local',{method:'POST',token});}catch{/* Local cookie is always cleared. Access token expires normally. */}}
        return send(200,{ok:true});
      }
      return send(503,{code:'WORKFLOW_NOT_MIGRATED',message:'This workflow is not enabled for the staging identity pilot.'});
    }catch(error){if(error.status===401)clearCookie(res);return send(error.status||503,{code:error.code||'SERVICE_UNAVAILABLE',message:error.status?error.message:'Staging service is temporarily unavailable.'});}
  };
}
export default createHandler();

