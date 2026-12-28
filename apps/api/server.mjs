import { createServer } from 'node:http';
import { readFile } from 'node:fs/promises';
import { resolve, dirname } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { createStore } from '../../packages/domain/store.mjs';
import { HttpError } from '../../packages/domain/policy.mjs';

const root=resolve(dirname(fileURLToPath(import.meta.url)),'../web');
const cookieName='gl_session';
export function makeServer(store,{demoMode=true}={}){
  if(!demoMode) throw new Error('Local development mode only. Production startup is disabled.');
  const limits=new Map();
  const cookie=(req)=>req.headers.cookie?.split(';').map(s=>s.trim()).find(s=>s.startsWith(cookieName+'='))?.slice(cookieName.length+1);
  const json=(res,status,body,headers={})=>{res.writeHead(status,{'Content-Type':'application/json; charset=utf-8','Cache-Control':'no-store',...headers});res.end(JSON.stringify(body));};
  async function body(req,max=24000){if(!req.headers['content-type']?.startsWith('application/json'))throw new HttpError(415,'JSON_REQUIRED','JSON required.');if(Number(req.headers['content-length'])>max)throw new HttpError(413,'BODY_TOO_LARGE','Request too large.');let chunks=[],size=0;for await(const part of req){size+=part.length;if(size>max)throw new HttpError(413,'BODY_TOO_LARGE','Request too large.');chunks.push(part);}try{const data=JSON.parse(Buffer.concat(chunks).toString('utf8'));if(!data||typeof data!=='object'||Array.isArray(data))throw Error();return data;}catch{throw new HttpError(400,'INVALID_JSON','Invalid JSON.');}}
  function auth(req){const user=store.authenticate(cookie(req));if(!user)throw new HttpError(401,'UNAUTHENTICATED','Please sign in.');return user;}
  return createServer(async(req,res)=>{
    res.setHeader('X-Content-Type-Options','nosniff');res.setHeader('X-Frame-Options','DENY');res.setHeader('Referrer-Policy','no-referrer');res.setHeader('Content-Security-Policy',"default-src 'self'; script-src 'self'; style-src 'self'; img-src 'self' data:; connect-src 'self'; object-src 'none'; base-uri 'none'; frame-ancestors 'none'");
    try{
      const url=new URL(req.url,'http://localhost'), path=url.pathname, method=req.method;
      if(path==='/api/v1/health'&&method==='GET')return json(res,200,{status:'ok',phase:4,environment:'local-demo',database:'sqlite',funding:store.sourceState().lastRun?.outcome||'not-synced',ai:store.modelStatus().configured?'configured':'local-evidence-only'});
      if(path.startsWith('/api/v1/')){
        if(!['GET','HEAD'].includes(method)){const origin=req.headers.origin;if(origin&&origin!==`http://${req.headers.host}`)throw new HttpError(403,'ORIGIN_DENIED','Cross-origin requests denied.');if(req.headers['x-grantlattice-request']!=='1')throw new HttpError(403,'CSRF_CHECK','Request header missing.');}
        if(path==='/api/v1/login'&&method==='POST'){
          const ip=req.socket.remoteAddress, entry=limits.get(ip)||{count:0,until:Date.now()+60000};if(Date.now()>entry.until){entry.count=0;entry.until=Date.now()+60000;}entry.count++;limits.set(ip,entry);if(entry.count>15)throw new HttpError(429,'RATE_LIMIT','Too many sign-in attempts. Try again shortly.');
          const data=await body(req), session=store.login(data.email,data.password);return json(res,200,session.user,{'Set-Cookie':`${cookieName}=${session.token}; HttpOnly; SameSite=Strict; Path=/; Max-Age=28800`});
        }
        if(path==='/api/v1/logout'&&method==='POST'){store.logout(cookie(req));return json(res,200,{ok:true},{'Set-Cookie':`${cookieName}=; HttpOnly; SameSite=Strict; Path=/; Max-Age=0`});}
        const user=auth(req), uid=user.id;
        if(path==='/api/v1/me'&&method==='GET')return json(res,200,user);
        if(path==='/api/v1/consulting/cases'&&method==='GET')return json(res,200,store.consultingList(uid,null));
        let caseRoute=path.match(/^\/api\/v1\/consulting\/cases\/([^/]+)(?:\/(.+))?$/);
        if(caseRoute){const [,cid,action]=caseRoute;
          if(!action&&method==='GET')return json(res,200,store.consultingView(uid,null,cid));
          if(action==='export'&&method==='GET')return json(res,200,store.consultingExport(uid,null,cid));
          const doc=action?.match(/^documents\/([^/]+)$/);if(doc&&method==='GET')return json(res,200,store.consultingDocument(uid,cid,doc[1]));
          if(action&&method==='POST')return json(res,200,store.consultingCommand(uid,null,cid,action,await body(req,60000)));
        }
        const importRoute=path.match(/^\/api\/v1\/consulting\/legacy\/([^/]+)\/import$/);if(importRoute&&method==='POST')return json(res,200,store.consultingAdopt(uid,null,importRoute[1],await body(req)));
        if(path==='/api/v1/consulting/enquiries'&&method==='GET')return json(res,200,store.consultantEnquiries(uid));
        if(path==='/api/v1/operations/overview'&&method==='GET')return json(res,200,store.ops(uid));
        let m=path.match(/^\/api\/v1\/consulting\/shared-grants\/([^/]+)$/);if(m&&method==='GET')return json(res,200,store.consultantGrant(uid,m[1]));
        m=path.match(/^\/api\/v1\/consulting\/enquiries\/([^/]+)\/status$/);if(m&&method==='POST')return json(res,200,store.changeEnquiry(uid,m[1],(await body(req)).status));
        m=path.match(/^\/api\/v1\/tenants\/([^/]+)\/(.+)$/);if(m){const [,tid,resource]=m;
          if(resource==='organization'&&method==='GET')return json(res,200,store.organization(uid,tid));
          if(resource==='organization'&&method==='PATCH')return json(res,200,store.updateOrganization(uid,tid,await body(req)));
          if(resource==='opportunities'&&method==='GET')return json(res,200,store.catalog(uid,tid));
          if(resource==='funding/source'&&method==='GET')return json(res,200,store.sourceStatus(uid,tid));
          if(resource==='funding/sync'&&method==='POST')return json(res,200,await store.syncSource(uid,tid,await body(req)));
          if(resource==='funding/alerts'&&method==='GET')return json(res,200,store.alerts(uid,tid));
          if(resource==='documents'&&method==='GET')return json(res,200,store.listDocuments(uid,tid));
          if(resource==='documents'&&method==='POST')return json(res,201,store.uploadDocument(uid,tid,await body(req,3*1024*1024)));
          if(resource==='facts'&&method==='GET')return json(res,200,store.facts(uid,tid));
          if(resource==='consulting/cases'&&method==='GET')return json(res,200,store.consultingList(uid,tid));
          if(resource==='consulting/cases'&&method==='POST')return json(res,201,store.consultingCreate(uid,tid,await body(req)));
          if(resource==='consulting/suggestions'&&method==='GET')return json(res,200,store.consultingSuggestions(uid,tid));
          if(resource==='consulting/preferences'&&method==='POST')return json(res,200,store.consultingPreference(uid,tid,await body(req)));
          const legacyRoute=resource.match(/^consulting\/legacy\/([^/]+)\/import$/);if(legacyRoute&&method==='POST')return json(res,200,store.consultingAdopt(uid,tid,legacyRoute[1],await body(req)));
          const customerCase=resource.match(/^consulting\/cases\/([^/]+)(?:\/(.+))?$/);
          if(customerCase){const [,cid,action]=customerCase;
            if(!action&&method==='GET')return json(res,200,store.consultingView(uid,tid,cid));
            if(action==='export'&&method==='GET')return json(res,200,store.consultingExport(uid,tid,cid));
            if(action&&method==='POST')return json(res,200,store.consultingCommand(uid,tid,cid,action,await body(req,60000)));
          }
          if(resource==='awards'&&method==='GET')return json(res,200,store.awardList(uid,tid));
          const awardRoute=resource.match(/^grants\/([^/]+)\/award(?:\/(.+))?$/);
          if(awardRoute){const [,gid,action]=awardRoute;
            if(!action&&method==='GET')return json(res,200,store.awardView(uid,tid,gid));
            if(!action&&method==='POST')return json(res,201,store.awardStart(uid,tid,gid,await body(req)));
            if(action==='export'&&method==='GET')return json(res,200,store.awardExport(uid,tid,gid));
            const report=action?.match(/^reports\/([^/]+)\/export$/);if(report&&method==='GET')return json(res,200,store.awardExport(uid,tid,gid,report[1]));
            if(action&&method==='POST')return json(res,200,store.awardCommand(uid,tid,gid,action,await body(req)));
          }
          if(resource==='proposals'&&method==='GET')return json(res,200,store.proposalList(uid,tid));
          const proposalRoute=resource.match(/^grants\/([^/]+)\/proposal(?:\/(.+))?$/);if(proposalRoute){const [,gid,action]=proposalRoute;
            if(!action&&method==='GET')return json(res,200,store.proposalView(uid,tid,gid));
            if(!action&&method==='POST')return json(res,201,store.proposalStart(uid,tid,gid));
            if(action==='extract'&&method==='POST')return json(res,200,store.proposalExtract(uid,tid,gid,await body(req)));
            if(action==='requirements'&&method==='POST')return json(res,200,store.proposalAddRequirement(uid,tid,gid,await body(req)));
            if(action==='guidance-review'&&method==='POST')return json(res,200,store.proposalGuidanceReview(uid,tid,gid,await body(req)));
            if(action==='budget/lines'&&method==='POST')return json(res,200,store.proposalBudgetLine(uid,tid,gid,await body(req)));
            if(action==='budget/review'&&method==='POST')return json(res,200,store.proposalBudgetReview(uid,tid,gid,await body(req)));
            if(action==='freeze'&&method==='POST')return json(res,200,store.proposalFreeze(uid,tid,gid,await body(req)));
            if(action==='review'&&method==='POST')return json(res,200,store.proposalReview(uid,tid,gid,await body(req)));
            if(action==='authorize'&&method==='POST')return json(res,200,store.proposalAuthorize(uid,tid,gid,await body(req)));
            if(action==='reopen'&&method==='POST')return json(res,200,store.proposalReopen(uid,tid,gid,await body(req)));
            if(action==='submission'&&method==='POST')return json(res,200,store.proposalSubmission(uid,tid,gid,await body(req)));
            let sub=action?.match(/^requirements\/([^/]+)$/);if(sub&&method==='PATCH')return json(res,200,store.proposalUpdateRequirement(uid,tid,gid,sub[1],await body(req)));
            sub=action?.match(/^sections\/([^/]+)$/);if(sub&&method==='PATCH')return json(res,200,store.proposalSection(uid,tid,gid,sub[1],await body(req,120000)));
            sub=action?.match(/^sections\/([^/]+)\/generate$/);if(sub&&method==='POST')return json(res,200,await store.proposalGenerate(uid,tid,gid,sub[1],await body(req)));
            sub=action?.match(/^budget\/lines\/([^/]+)$/);if(sub&&method==='DELETE')return json(res,200,store.proposalBudgetDelete(uid,tid,gid,sub[1],await body(req)));
            sub=action?.match(/^versions\/([^/]+)\/export$/);if(sub&&method==='GET')return json(res,200,store.proposalExport(uid,tid,gid,sub[1]));
          }
          let sub=resource.match(/^documents\/([^/]+)\/versions$/);if(sub&&method==='GET')return json(res,200,store.listVersions(uid,tid,sub[1]));
          sub=resource.match(/^documents\/([^/]+)\/versions\/([^/]+)$/);if(sub&&method==='GET')return json(res,200,store.readDocument(uid,tid,sub[1],sub[2]));
          sub=resource.match(/^documents\/([^/]+)$/);if(sub&&method==='DELETE')return json(res,200,store.deleteDocument(uid,tid,sub[1]));
          sub=resource.match(/^facts\/([^/]+)\/review$/);if(sub&&method==='POST')return json(res,200,store.reviewFact(uid,tid,sub[1],await body(req)));
          sub=resource.match(/^opportunities\/([^/]+)\/watch$/);if(sub&&method==='POST')return json(res,200,store.setWatch(uid,tid,sub[1],(await body(req)).enabled));
          sub=resource.match(/^opportunities\/([^/]+)\/versions$/);if(sub&&method==='GET')return json(res,200,store.versions(uid,tid,sub[1]));
          sub=resource.match(/^funding\/alerts\/([^/]+)\/read$/);if(sub&&method==='POST')return json(res,200,store.readAlert(uid,tid,sub[1]));
          if(resource==='grants'&&method==='GET')return json(res,200,store.grants(uid,tid));
          if(resource==='grants'&&method==='POST')return json(res,200,store.saveGrant(uid,tid,(await body(req)).opportunityId));
          if(resource==='activity'&&method==='GET')return json(res,200,store.activity(uid,tid));
          if(resource==='enquiries'&&method==='GET')return json(res,200,store.customerEnquiries(uid,tid));
          if(resource==='enquiries'&&method==='POST')return json(res,201,store.requestEnquiry(uid,tid,await body(req)));
          const transition=resource.match(/^grants\/([^/]+)\/transition$/);if(transition&&method==='POST')return json(res,200,store.moveGrant(uid,tid,transition[1],(await body(req)).stage));
          const revoke=resource.match(/^access-grants\/([^/]+)\/revoke$/);if(revoke&&method==='POST')return json(res,200,store.revokeAccess(uid,tid,revoke[1]));
        }
        throw new HttpError(404,'NOT_FOUND','Endpoint not found.');
      }
      if(method!=='GET')throw new HttpError(405,'METHOD_NOT_ALLOWED','Method not allowed.');
      const files={'/':'index.html','/index.html':'index.html','/styles.css':'styles.css','/app.js':'app.js','/phase1.js':'phase1.js','/phase1-actions.js':'phase1-actions.js','/phase2.js':'phase2.js','/phase2-actions.js':'phase2-actions.js','/phase3.js':'phase3.js','/phase3-actions.js':'phase3-actions.js','/phase4.js':'phase4.js','/phase4-actions.js':'phase4-actions.js'};
      if(!files[path])throw new HttpError(404,'NOT_FOUND','Page not found.');
      const filename=files[path],data=await readFile(resolve(root,filename)),type=filename.endsWith('.css')?'text/css':filename.endsWith('.js')?'text/javascript':'text/html';res.writeHead(200,{'Content-Type':`${type}; charset=utf-8`,'Cache-Control':'no-cache'});res.end(data);
    }catch(e){if(!(e instanceof HttpError))console.error('Request failed',e.message);json(res,e.status||500,{code:e.code||'INTERNAL_ERROR',message:e.status?e.message:'An unexpected error occurred.'});}
  });
}
if(process.argv[1]&&import.meta.url===pathToFileURL(resolve(process.argv[1])).href){
  const host=process.env.HOST||'127.0.0.1';if(!['127.0.0.1','localhost','::1'].includes(host))throw new Error('Phase 0 demo may bind only to loopback.');
  const store=createStore(resolve(process.env.GRANTLATTICE_DB||'data/grantlattice.sqlite'));
  const server=makeServer(store,{demoMode:process.env.DEMO_MODE!=='false'});server.listen(Number(process.env.PORT||4173),host,()=>console.log(`GrantLattice local demo: http://${host}:${server.address().port}`));
}
