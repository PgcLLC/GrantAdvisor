// Browser regression against synthetic authenticated API responses; no real accounts or secrets.
import assert from 'node:assert/strict';
import {readFile} from 'node:fs/promises';
import {resolve,extname} from 'node:path';
import {pathToFileURL} from 'node:url';
const {chromium}=await import(pathToFileURL(resolve(process.env.GL_BROWSER_DEPS,'node_modules/playwright/index.mjs')).href);
const browser=await chromium.launch({channel:'chrome',headless:true,args:['--no-sandbox']});
const page=await browser.newPage();
const failures=[],calls=[];
page.on('pageerror',e=>failures.push(e.message));
const tenant='12345678-1234-1234-1234-123456789014';
const status={filings:100,awards:1260,states:44};
let watch={state:'FL',city:'Miami',topic:'education',min_amount:0,enabled:true,revision:1};
let multiProfiles=[];const multiProfileId='12345678-1234-1234-1234-123456789015';
const assets=new Set(['index.html','styles.css','app.js','phase1.js','phase1-actions.js','phase2.js','phase2-actions.js','phase3.js','phase3-actions.js','phase4.js','phase4-actions.js','geography.js','geo-directory.json']);
await page.route('http://grantlattice.test/**',async route=>{
 const path=new URL(route.request().url()).pathname;
 if(path.startsWith('/api/v1/')){
  const name=path.slice('/api/v1/'.length),body=route.request().postDataJSON()||{};calls.push({name,body});
  const api={
   health:{status:'ok',environment:'staging-identity',workspaceAccess:'workspace-v2',localFundingAccess:'catalog-v1',philanthropyAccess:'irs-v1',philanthropyCoverage:status,countyMatchingAccess:'census-2020-v1',countyMatchingCoverage:{vintage:'2020 Census',counties:3143},multiFundingAccess:'portfolios-v1',multiFundingCountyReady:true,fundingIntelligenceAccess:'government-v1',fundingIntelligenceCoverage:{records:30,states:9,state_programs:11,county_programs:8,municipal_programs:11,actionable_or_upcoming:11,directories:13,review_due:0,alert_scheduler:{active:true,last_status:'succeeded'}}},
   me:{id:'fixture-user',name:'Test owner',platform_role:null,memberships:[{id:tenant,name:'Test nonprofit',role:'owner'}]},
   workspace:{kind:'customer',role:'owner',organization:{name:'Test nonprofit',legal_type:'Nonprofit',geography:'US',currency:'USD',mission:'Education'},grants:[],cases:[],consultants:[]},
   pipeline:{grants:[],documents:[],alerts:[]},
   'local-funding-search':{records:[],catalog_count:64,coverage_states:51},
   'irs-search':{records:[],total:0,offset:0,status,county:body.county?{name:'Orange County',state:'CA'}:null},
   'irs-alerts':{watch,history:[],deadlines:[],last_run:'2026-12-29T12:57:13Z'},
   'irs-watch':{saved:true},'multi-watch-list':{profiles:multiProfiles,inbox:{history:[],deadlines:[]}},'multi-funding-search':{total:0,offset:0,records:[]},'multi-watch-save':{id:multiProfileId,saved:true},'multi-watch-delete':{deleted:true}
  };
  if(name==='multi-watch-save')multiProfiles=[{id:multiProfileId,name:body.name,scopes:body.locations,topic:body.topic,min_amount:body.min_amount,cadence:body.cadence,enabled:body.enabled,revision:1,last_checked:null}];
  if(name==='multi-watch-delete')multiProfiles=[];
  if(name==='irs-watch')watch={...watch,state:body.state,city:body.city,revision:watch.revision+1};
  if(!(name in api)){failures.push('Unexpected API '+name);return route.fulfill({status:500,json:{message:'Unexpected fixture API'}});}
  return route.fulfill({json:api[name]});
 }
 const file=path==='/'?'index.html':path.slice(1);
 if(!assets.has(file))return route.fulfill({status:404,body:''});
 const types={'.html':'text/html','.js':'text/javascript','.css':'text/css','.json':'application/json'};
 return route.fulfill({contentType:types[extname(file)],body:await readFile(resolve('apps/web',file))});
});
const options=selector=>page.locator(selector+' option').allTextContents();
const waitForResult=()=>page.locator('[data-geo-results]').waitFor({state:'visible'});
try{
 await page.goto('http://grantlattice.test/');
 await page.getByRole('button',{name:'Local foundations',exact:true}).click();
 const local='#hosted-local-form';
 assert.equal(await page.locator(local+' select[name=place_choice]').isDisabled(),true);
 await page.locator(local+' select[name=state]').selectOption('CA');
 let opts=await options(local+' select[name=place_choice]');
 assert.ok(opts.includes('Los Angeles County'));assert.ok(opts.includes('Los Angeles'));assert.ok(!opts.includes('Miami-Dade County'));assert.ok(!opts.includes('Des Moines'));
 await page.locator(local+' select[name=place_choice]').selectOption('county:06037');
 await page.getByRole('button',{name:'Search local funding'}).click();await waitForResult();
 assert.equal(calls.filter(c=>c.name==='local-funding-search').at(-1).body.place,'Los Angeles County');
 assert.match(await page.locator('[data-geo-results]').innerText(),/Results for California · Los Angeles County/);
 await page.locator(local+' select[name=state]').selectOption('FL');
 assert.equal(await page.locator(local+' select[name=place_choice]').inputValue(),'');
 assert.equal(await page.locator('[data-geo-results]').isHidden(),true);
 opts=await options(local+' select[name=place_choice]');assert.ok(opts.includes('Miami-Dade County'));assert.ok(!opts.includes('Los Angeles County'));
 await page.locator(local+' select[name=state]').selectOption('');
 assert.equal(await page.locator(local+' select[name=place_choice]').isDisabled(),true);
 await page.getByRole('button',{name:'Funder intelligence',exact:true}).click();
 const irs='#hosted-irs-form';
 await page.locator(irs+' select[name=state]').selectOption('CA');
 assert.ok((await options(irs+' select[name=county]')).includes('Los Angeles County'));
 await page.locator(irs+' select[name=county]').selectOption('06037');
 opts=await options(irs+' select[name=city_choice]');assert.ok(opts.includes('Los Angeles'));assert.ok(!opts.includes('Anaheim'));
 await page.locator(irs+' select[name=city_choice]').selectOption('city:Los Angeles');
 await page.locator(irs+' select[name=county]').selectOption('06059');
 assert.equal(await page.locator(irs+' select[name=city_choice]').inputValue(),'');
 opts=await options(irs+' select[name=city_choice]');assert.ok(opts.includes('Anaheim'));assert.ok(!opts.includes('Los Angeles'));
 await page.locator(irs+' select[name=city_choice]').selectOption('city:Anaheim');
 await page.getByRole('button',{name:'Search historical giving'}).click();await waitForResult();
 const submitted=calls.filter(c=>c.name==='irs-search').at(-1).body;
 assert.equal(submitted.state,'CA');assert.equal(submitted.county,'06059');assert.equal(submitted.city,'Anaheim');
 await page.getByRole('button',{name:'Funding alerts',exact:true}).click();
 const alert='#hosted-irs-watch';
 assert.equal(await page.locator(alert+' select[name=city_choice]').inputValue(),'city:Miami');
 await page.locator(alert+' select[name=state]').selectOption('CA');
 assert.equal(await page.locator(alert+' select[name=city_choice]').inputValue(),'');
 assert.ok(!(await options(alert+' select[name=city_choice]')).includes('Miami'));
 await page.getByRole('button',{name:'Save funding watch'}).click();
 await page.waitForFunction(()=>document.querySelector('#hosted-irs-watch select[name=state]')?.value==='CA'&&document.querySelector('#hosted-irs-watch button')?.disabled===false);
 assert.equal(calls.filter(c=>c.name==='irs-watch').at(-1).body.city,'');
 await page.getByRole('button',{name:'Multi-location funding',exact:true}).click();
 const multi='#multi-form';
 await page.locator(multi+' select[name=new_state]').selectOption('FL');
 await page.locator(multi+' select[name=new_kind]').selectOption('city');
 await page.locator(multi+' select[name=new_place]').selectOption('Miami');
 await page.getByRole('button',{name:'Add location',exact:true}).click();
 await page.locator(multi+' select[name=new_state]').selectOption('FL');
 await page.locator(multi+' select[name=new_kind]').selectOption('county');
 assert.ok(!(await options(multi+' select[name=new_place]')).includes('Los Angeles County'));
 await page.locator(multi+' select[name=new_place]').selectOption('12086');
 await page.getByRole('button',{name:'Add location',exact:true}).click();
 await page.locator(multi+' select[name=new_state]').selectOption('CA');
 await page.getByRole('button',{name:'Add location',exact:true}).click();
 assert.equal(await page.locator('[data-multi-remove]').count(),3);
 await page.locator(multi+' select[name=source]').selectOption('government');
 await page.locator(multi+' select[name=level]').selectOption('Municipal government');
 await page.locator(multi+' select[name=applicant]').selectOption('nonprofit');
 await page.getByRole('button',{name:'Search selected locations'}).click();
 await page.getByText('0 distinct reviewed leads', {exact:false}).waitFor();
 const scopes=[{state:'FL',kind:'city',value:'Miami'},{state:'FL',kind:'county',value:'12086'},{state:'CA',kind:'state',value:''}];
 const governmentSearch=calls.filter(c=>c.name==='multi-funding-search').at(-1).body;
 assert.deepEqual(governmentSearch.locations,scopes);assert.equal(governmentSearch.source,'government');assert.equal(governmentSearch.level,'Municipal government');assert.equal(governmentSearch.applicant,'nonprofit');
 await page.locator(multi+' input[name=profile_name]').fill('East & West');
 await page.locator(multi+' select[name=cadence]').selectOption('weekly');
 await page.getByRole('button',{name:'Save portfolio',exact:true}).click();
 await page.locator(multi+' select[name=profile] option[value="'+multiProfileId+'"]').waitFor({state:'attached'});
 assert.equal(calls.filter(c=>c.name==='multi-watch-save').at(-1).body.cadence,'weekly');
 await page.getByRole('button',{name:'New portfolio',exact:true}).click();
 assert.equal(await page.locator('[data-multi-remove]').count(),0);
 await page.locator(multi+' select[name=profile]').selectOption(multiProfileId);
 assert.equal(await page.locator('[data-multi-remove]').count(),3);
 assert.deepEqual(failures,[]);
 console.log('PASS: browser state -> county/city cascades, stale results hidden, nationwide and alert scope.');
}finally{await browser.close();}
