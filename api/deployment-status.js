// Staging-only, server-side Supabase identity gateway. Production remains closed.
// No service-role key, demo DB, user-supplied upstream URL, refresh token, or table CRUD.
const origin='https://eslnhqlukedkrxcajowo.supabase.co';
const version='20261228000200';
const workspaceVersion='20261228000300';
const publicTopics=['','education','health','housing','environment','community development','arts','workforce','research'];
const cookie='__Host-gl_staging_session';
const closed={status:'unavailable',environment:'hosted-preview',database:'not-connected',code:'BACKEND_NOT_CONFIGURED',message:'The hosted frontend is available. Secure authentication and the database integration are not yet configured.'};
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const jwt=v=>typeof v==='string'&&v.length<=3500&&/^[\w-]+\.[\w-]+\.[\w-]+$/.test(v);
const failure=(status,code,message)=>Object.assign(Error(message),{status,code});
function clearCookie(res){res.setHeader('Set-Cookie',`${cookie}=; Path=/; HttpOnly; Secure; SameSite=Strict; Max-Age=0`);}
function readCookie(req){const matches=(req.headers?.cookie||'').split(';').map(s=>s.trim()).filter(s=>s.startsWith(cookie+'='));const v=matches.length===1?matches[0].slice(cookie.length+1):null;return jwt(v)?v:null;}
function route(req){const u=new URL(req.url||'/','https://grantlattice.invalid');return u.pathname.startsWith('/api/v1/')?u.pathname.slice(8):u.pathname==='/api/deployment-status'?u.searchParams.get('gl_route'):null;}
async function jsonBody(req){
  const h=req.headers||{};
  if(!String(h['content-type']||'').startsWith('application/json')||Number(h['content-length'])>4096)throw failure(400,'INVALID_REQUEST','Invalid request.');
  let data=req.body;
  if(data===undefined){let size=0;const chunks=[];for await(const b of req){size+=b.length;if(size>4096)throw failure(400,'INVALID_REQUEST','Invalid request.');chunks.push(b);}data=Buffer.concat(chunks).toString('utf8');}
  if(typeof data==='string'){try{data=JSON.parse(data);}catch{throw failure(400,'INVALID_REQUEST','Invalid request.');}}
  if(!data||typeof data!=='object'||Array.isArray(data)||Buffer.byteLength(JSON.stringify(data))>4096)throw failure(400,'INVALID_REQUEST','Invalid request.');
  return data;
}
export function createHandler({env=process.env,request=fetch}={}){
  const key=env.SUPABASE_PUBLISHABLE_KEY;
  const enabled=env.VERCEL_TARGET_ENV==='staging'&&env.GRANTLATTICE_STAGING_AUTH==='1'&&typeof key==='string'&&/^sb_publishable_[A-Za-z0-9_-]+$/.test(key);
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
  async function searchFunding(topic){
    // Only approved generic public topics leave GrantLattice. Never forward cookies, keys or organization data.
    const response=await request('https://api.grants.gov/v1/api/search2',{method:'POST',redirect:'error',signal:AbortSignal.timeout(8000),headers:{'Content-Type':'application/json','Accept':'application/json'},body:JSON.stringify({rows:12,keyword:topic,oppStatuses:'posted|forecasted',startRecordNum:0})});
    if(!response.ok||Number(response.headers.get('content-length'))>2_000_000||!response.body)throw failure(503,'SOURCE_UNAVAILABLE','Grants.gov is temporarily unavailable.');
    const reader=response.body.getReader(),chunks=[];let size=0;
    try{while(true){const {done,value}=await reader.read();if(done)break;size+=value.byteLength;if(size>2_000_000)throw failure(503,'SOURCE_UNAVAILABLE','The source response was too large.');chunks.push(Buffer.from(value));}}finally{await reader.cancel().catch(()=>{});}
    const raw=JSON.parse(Buffer.concat(chunks).toString('utf8'));
    if(Number(raw.errorcode)!==0||!Array.isArray(raw.data?.oppHits))throw failure(503,'SOURCE_UNAVAILABLE','Grants.gov did not return a valid result.');
    const clean=v=>String(v??'').replace(/[\u0000-\u001f]/g,' ').trim().slice(0,600);
    const date=v=>{const s=clean(v);const m=s.match(/^(\d{2})\/(\d{2})\/(\d{4})$/);const d=m?`${m[3]}-${m[1]}-${m[2]}`:/^\d{4}-\d{2}-\d{2}$/.test(s)?s:null;return d&&Number.isFinite(Date.parse(d+'T00:00:00Z'))&&new Date(d+'T00:00:00Z').toISOString().slice(0,10)===d?d:null;};
    const records=raw.data.oppHits.slice(0,12).filter(o=>/^\d{1,15}$/.test(String(o.id))&&clean(o.title)&&['posted','forecasted'].includes(String(o.oppStatus).toLowerCase())).map(o=>({id:String(o.id),title:clean(o.title),funder:clean(o.agencyName||o.agencyCode)||'Agency not stated',number:clean(o.number),deadline:date(o.closeDate),status:String(o.oppStatus).toLowerCase(),source_url:'https://www.grants.gov/search-results-detail/'+o.id}));
    return {source:'Grants.gov',retrieved_at:new Date().toISOString(),total:Number.isSafeInteger(raw.data.hitCount)?raw.data.hitCount:null,records};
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
        return send(200,{status:'ok',environment:'staging-identity',database:'supabase',schemaVersion:ready?workspaceVersion:version,auth:'invitation-only',workspaceAccess:ready?'workspace-v1':'identity-only'});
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
