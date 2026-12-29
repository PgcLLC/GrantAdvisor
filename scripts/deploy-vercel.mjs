import { readFile, lstat, realpath, appendFile } from 'node:fs/promises';
import { resolve, dirname, relative, sep, isAbsolute } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { setTimeout as sleep } from 'node:timers/promises';

// Explicitly exclude local SQLite, uploads, keys, env files, draft schemas and docs.
export const deployPaths = Object.freeze([
  'package.json','vercel.json','scripts/build-vercel.mjs','api/deployment-status.js',
  'apps/web/index.html','apps/web/styles.css','apps/web/app.js','apps/web/geography.js','apps/web/geo-directory.json',
  'apps/web/phase1.js','apps/web/phase1-actions.js','apps/web/phase2.js','apps/web/phase2-actions.js',
  'apps/web/phase3.js','apps/web/phase3-actions.js','apps/web/phase4.js','apps/web/phase4-actions.js'
]);
const root=resolve(dirname(fileURLToPath(import.meta.url)),'..');
const repository='PgcLLC/GrantAdvisor';
const slug='velopde';
const projectName='grantadvisor';

export async function collectFiles(folder=root){
  const base=await realpath(folder); let total=0; const files=[];
  for(const file of deployPaths){
    const path=resolve(base,file);
    const actual=await realpath(path);
    const rel=relative(base,actual);
    if(rel==='..'||rel.startsWith('..'+sep)||isAbsolute(rel)||!(await lstat(path)).isFile())throw Error('Unsafe deployment asset path.');
    const bytes=await readFile(actual); total+=bytes.length;
    if(total>2_000_000)throw Error('Deployment assets exceed the reviewed size limit.');
    files.push({file,data:bytes.toString('base64'),encoding:'base64'});
  }
  return files;
}

export function deploymentBody({branch,sha,projectId,files}){
  if(!['staging','main'].includes(branch)||!/^([a-f0-9]{40})$/.test(sha)||!/^prj_[a-zA-Z0-9]+$/.test(projectId))throw Error('Invalid deployment identity.');
  if(!Array.isArray(files)||files.length!==deployPaths.length||!deployPaths.every(p=>files.some(f=>f.file===p&&f.encoding==='base64')))throw Error('Deployment manifest must match reviewed files.');
  return {name:projectName,project:projectId,files,
    projectSettings:{framework:null,buildCommand:'npm run build:vercel',outputDirectory:'dist',nodeVersion:'22.x',skipGitConnectDuringLink:true},
    meta:{grantlatticeRepo:repository,grantlatticeBranch:branch,grantlatticeCommit:sha},
    ...(branch==='main'?{target:'production'}:{customEnvironmentSlugOrId:'staging'})};
}

export async function deploy({env=process.env,request=fetch,pause=sleep,files}={}){
  const {VERCEL_TOKEN:token,VERCEL_PROJECT_ID:projectId,VERCEL_TEAM_SLUG:teamSlug,GITHUB_REF_NAME:branch,GITHUB_SHA:sha,GITHUB_REPOSITORY:repo,GITHUB_REF_TYPE:refType}=env;
  if(repo!==repository||refType!=='branch'||teamSlug!==slug)throw Error('Only the authorized repository, branches and Vercel team can deploy.');
  if(!token||!projectId)throw Error('Configure VERCEL_TOKEN and VERCEL_PROJECT_ID in this GitHub environment.');
  const body=deploymentBody({branch,sha,projectId,files:files??await collectFiles()});
  async function api(path,method='GET',payload){
    const url=new URL('https://api.vercel.com'+path);
    url.searchParams.set('slug',teamSlug);
    if(method==='POST')url.searchParams.set('skipAutoDetectionConfirmation','1');
    const response=await request(url,{method,redirect:'error',headers:{Authorization:'Bearer '+token,'Content-Type':'application/json'},...(payload?{body:JSON.stringify(payload)}:{}),signal:AbortSignal.timeout(30000)});
    const result=await response.json();
    if(!response.ok)throw Error('Vercel API '+method+' returned HTTP '+response.status+'.');
    return result;
  }
  const project=await api('/v9/projects/'+encodeURIComponent(projectId));
  if(project.id!==projectId||project.name!==projectName)throw Error('Vercel project identity mismatch; refusing deployment.');
  if(project.link)throw Error('Project is linked to Git; refusing duplicate deployment until the integration is reviewed.');
  const created=await api('/v13/deployments','POST',body);
  if(typeof created.id!=='string'||!/^dpl_[a-zA-Z0-9]+$/.test(created.id))throw Error('Vercel returned an invalid deployment ID.');
  let current=created;
  for(let attempt=0;attempt<90;attempt++){
    if(current.readyState==='READY')break;
    if(['ERROR','CANCELED','CANCELLED'].includes(current.readyState))throw Error('Deployment did not complete: '+current.id);
    await pause(10000);current=await api('/v13/deployments/'+encodeURIComponent(created.id));
  }
  if(current.readyState!=='READY')throw Error('Timed out waiting for deployment '+created.id);
  const host=current.url;
  if(typeof host!=='string'||!/^grantadvisor-[a-z0-9-]+\.vercel\.app$/.test(host))throw Error('Unexpected deployment URL; inspect Vercel before testing.');
  const uniqueUrl='https://'+host;
  const url=branch==='main'?'https://grantadvisor-lilac.vercel.app':uniqueUrl;
  // Never send the Vercel API access token to a deployed application.
  const headers=branch==='staging'&&env.VERCEL_PREVIEW_BYPASS?{'x-vercel-protection-bypass':env.VERCEL_PREVIEW_BYPASS}:{};
  const get=path=>request(url+path,{method:'GET',redirect:'manual',headers,signal:AbortSignal.timeout(30000)});
  const home=await get('/');
  if(branch==='staging'&&[401,403,302,307,308].includes(home.status)&&!env.VERCEL_PREVIEW_BYPASS){
    console.warn('Staging is READY but protected. Verify the URL in a signed-in browser before production.');
    return {id:created.id,url,uniqueUrl,verified:false};
  }
  if(home.status!==200||!(await home.text()).includes('GrantLattice'))throw Error('Frontend smoke check failed at '+url);
  const style=await get('/styles.css');
  if(style.status!==200||!style.headers.get('content-type')?.includes('text/css'))throw Error('Stylesheet smoke check failed.');
  const health=await get('/api/v1/health'),status=await health.json();
  if(branch==='main'){
    if(health.status!==503||status.code!=='BACKEND_NOT_CONFIGURED')throw Error('Expected fail-closed production backend status.');
  }else{
    if(health.status!==200||status.environment!=='staging-identity'||status.database!=='supabase'||status.schemaVersion!=='20261228000400'||status.workspaceAccess!=='workspace-v2'||status.localFundingAccess!=='catalog-v1'||status.localFundingCoverage?.jurisdictions!==51||status.philanthropyAccess!=='irs-v1')throw Error('Staging database and workspace verification failed.');
    const me=await get('/api/v1/me');if(me.status!==401)throw Error('Staging anonymous identity access was not denied.');
  }
  return {id:created.id,url,uniqueUrl,verified:true};
}

if(process.argv[1]&&import.meta.url===pathToFileURL(resolve(process.argv[1])).href){
  try{
    const result=await deploy();
    const summary='Vercel deployment: '+result.id+'\nURL: '+result.url+'\nFrontend / API smoke check: '+(result.verified?'passed for requested environment':'requires authenticated browser verification')+'\n';
    console.log(summary);
    if(process.env.GITHUB_STEP_SUMMARY)await appendFile(process.env.GITHUB_STEP_SUMMARY,summary);
  }catch(error){console.error(error.message);process.exitCode=1;}
}

