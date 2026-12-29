import test from 'node:test';
import assert from 'node:assert/strict';
import {collectFiles, deploymentBody, deploy, deployPaths} from '../scripts/deploy-vercel.mjs';
const files=await collectFiles();
const sha='a'.repeat(40), projectId='prj_Test123';
const config={sha,projectId,files};
test('only explicitly reviewed frontend and status function files are deployed',()=>{
  assert.deepEqual(files.map(f=>f.file),deployPaths);
  assert.equal(files.length,15);
  assert.equal(files.some(f=>/\.env|sqlite|\.key|supabase|data\//.test(f.file)),false);
});
test('staging and main are mapped to distinct Vercel targets',()=>{
  assert.equal(deploymentBody({...config,branch:'staging'}).customEnvironmentSlugOrId,'staging');
  assert.equal(deploymentBody({...config,branch:'staging'}).target,undefined);
  assert.equal(deploymentBody({...config,branch:'main'}).target,'production');
  assert.throws(()=>deploymentBody({...config,branch:'feature'}));
  assert.throws(()=>deploymentBody({...config,branch:'staging',files:files.slice(1)}));
});
test('deployment guards target the correct project; access token stays on API domain',async()=>{
  const env={VERCEL_TOKEN:'test-token',VERCEL_PROJECT_ID:projectId,VERCEL_TEAM_SLUG:'velopde',GITHUB_REF_NAME:'staging',GITHUB_SHA:sha,GITHUB_REPOSITORY:'PgcLLC/GrantAdvisor',GITHUB_REF_TYPE:'branch'};
  const calls=[];
  const request=async(url,options)=>{
    const u=new URL(url);calls.push({url:u.toString(),headers:options.headers,method:options.method});
    if(u.hostname==='api.vercel.com'){
      assert.equal(options.headers.Authorization,'Bearer test-token');
      if(u.pathname.startsWith('/v9/projects/'))return Response.json({id:projectId,name:'grantadvisor'});
      if(options.method==='POST'){assert.equal(JSON.parse(options.body).customEnvironmentSlugOrId,'staging');return Response.json({id:'dpl_Test123',url:'grantadvisor-test.vercel.app',readyState:'READY'});}
    }
    assert.equal(options.headers.Authorization,undefined);
    if(u.pathname==='/')return new Response('<title>GrantLattice</title>');
    if(u.pathname==='/styles.css')return new Response('body{}',{headers:{'content-type':'text/css'}});
    if(u.pathname==='/api/v1/health')return Response.json({status:'ok',environment:'staging-identity',database:'supabase',schemaVersion:'20261228000400',workspaceAccess:'workspace-v2',localFundingAccess:'catalog-v1',localFundingCoverage:{jurisdictions:51,records:64},philanthropyAccess:'irs-v1'});
    if(u.pathname==='/api/v1/me')return Response.json({code:'UNAUTHENTICATED'},{status:401});
    throw Error('Unexpected request');
  };
  const result=await deploy({env,request,files,pause:async()=>{}});
  assert.equal(result.verified,true);assert.equal(calls.length,6);
  await assert.rejects(deploy({env:{...env,GITHUB_REPOSITORY:'other/repo'},request,files}),/authorized/);
});

