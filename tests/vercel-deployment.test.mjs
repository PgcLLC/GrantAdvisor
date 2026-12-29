import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import {createHandler} from '../api/deployment-status.js';

test('Vercel builds the isolated frontend and routes API requests to a fail-closed handler', () => {
  const config=JSON.parse(readFileSync(new URL('../vercel.json',import.meta.url),'utf8'));
  const pkg=JSON.parse(readFileSync(new URL('../package.json',import.meta.url),'utf8'));
  assert.equal(config.outputDirectory,'dist');
  assert.equal(config.buildCommand,'npm run build:vercel');
  assert.equal(pkg.scripts['build:vercel'],'node scripts/build-vercel.mjs');
  assert.deepEqual(config.rewrites.slice(-1),[{source:'/api/v1/:path*',destination:'/api/deployment-status'}]);
  for(const route of ['health','login','activate','me','logout','workspace','create-workspace','consulting-request','consulting-transition','funding-search','local-funding-search','local-funding-save','irs-search','irs-alerts','irs-watch','irs-counties'])assert.ok(config.rewrites.some(r=>r.source===`/api/v1/${route}`&&r.destination===`/api/deployment-status?gl_route=${route}`));
  const html=readFileSync(new URL('../apps/web/index.html',import.meta.url),'utf8');
  assert.match(html,/src="\/app\.js"/);
  assert.match(html,/href="\/styles\.css"/);
});

test('Hosted API refuses all client operations without touching data', async () => {
  const handler=createHandler({env:{VERCEL_TARGET_ENV:'production',GRANTLATTICE_STAGING_AUTH:'1',SUPABASE_PUBLISHABLE_KEY:'sb_publishable_test'},request:()=>{throw Error('Production must not call staging.');}});
  for(const method of ['GET','POST','PATCH','DELETE']){
    const headers={}; let response;
    const res={setHeader:(k,v)=>headers[k]=v,end:body=>response=JSON.parse(body)};
    await handler({method},res);
    assert.equal(res.statusCode,503);
    assert.equal(headers['Cache-Control'],'no-store');
    assert.equal(response.code,'BACKEND_NOT_CONFIGURED');
    assert.equal(response.environment,'hosted-preview');
    assert.equal(response.database,'not-connected');
  }
});
