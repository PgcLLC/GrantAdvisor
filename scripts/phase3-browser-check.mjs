import {createRequire} from 'node:module';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import assert from 'node:assert/strict';
import {createStore} from '../packages/domain/store.mjs';
import {makeServer} from '../apps/api/server.mjs';
import {U,T,G,START,END,today,shift,upload,agreementText,submitProposal} from '../tests/fixtures/award.mjs';
const require=createRequire(import.meta.url),{chromium}=require(process.env.GRANTLATTICE_PLAYWRIGHT_MODULE||'playwright');
const s=createStore();submitProposal(s);const agreement=upload(s,'award.txt','Award agreement',agreementText());const financial=upload(s,'receipt.txt','Financial evidence','Fictional receipt for materials.');const delivery=upload(s,'delivery.txt','Program evidence','Fictional delivery report.');
const server=makeServer(s);await new Promise(r=>server.listen(0,'127.0.0.1',r));const browser=await chromium.launch({...(process.env.GRANTLATTICE_CHROME_PATH?{executablePath:process.env.GRANTLATTICE_CHROME_PATH}:{}),headless:true});const page=await browser.newPage({viewport:{width:1440,height:900},acceptDownloads:true});const errors=[];page.on('pageerror',e=>errors.push(e.message));page.on('response',async r=>{if(r.status()>=400&&r.url().includes('/award'))console.log('AWARD HTTP',r.status(),await r.text().catch(()=>''));});
const click=sel=>page.locator(sel).click(),fill=(name,v)=>page.locator('#aw-'+name).fill(String(v)),select=(name,v)=>page.locator('#aw-'+name).selectOption(String(v)),check=name=>page.locator('#award-action-form [name="'+name+'"]').check();
const tab=t=>click('[data-award-tab="'+t+'"]');
const act=(action,id='')=>click('[data-award-action="'+action+'"]'+(id?'[data-award-id="'+id+'"]':''));
async function submit(){let before=s.awardView(U,T,G).award?.revision||0;await click('#award-action-form button[type=submit]');await page.locator('#award-action-form').waitFor({state:'detached',timeout:8000});await page.waitForFunction(n=>document.querySelector('.heading p')?.textContent.includes('revision '+n),before+1,{timeout:8000});}
async function open(who){await click('[data-login="'+who+'"]');await click('[data-nav="Awards"]');await click('[data-award-open="'+G+'"]');}
async function switchTo(who){await click('.topbar [data-action="logout"]');await open(who);}
async function review(action,id){await act(action,id);await fill('notes','Independent review of exact record and evidence.');await submit();}
try{
 await page.goto('http://127.0.0.1:'+server.address().port);await open('northstar');await act('start');await check('confirmed');await submit();
 await act('agreement');await select('versionId',agreement.version_id);await submit();
 await act('terms');await fill('reference','DEMO-1');await fill('amount','10000.00');await fill('start',START);await fill('end',END);await fill('restrictions','Eligible costs only.');await check('confirmed');await submit();
 for(const clause of s.awardView(U,T,G).award.clauses){await act('clause',String(clause.line));await select('state','required');await fill('note','Verified source clause.');await submit();}
 await tab('Obligations');for(const clause of s.awardView(U,T,G).award.clauses){await act('obligation');await select('line',clause.line);await fill('title','Source obligation '+clause.line);await select('owner',U);await fill('due',shift(20));await fill('evidenceRequired','Current delivery evidence');await submit();}
 await tab('Finance');await act('baseline');await select('category','Supplies');await fill('amount','10000.00');await submit();
 await tab('Agreement');assert.equal(await page.locator('[data-award-action=setup-submit]').isEnabled(),true);await act('setup-submit');await check('confirmed');await submit();
 await switchTo('northreview');await review('setup-review');await switchTo('northstar');await act('activate');await fill('notes','Verified award acceptance.');await check('confirmed');await submit();
 await tab('Obligations');for(const o of s.awardView(U,T,G).award.obligations){await act('obligation-submit',o.id);await select('versionId',delivery.version_id);await fill('notes','Current completion evidence.');await submit();}
 await tab('Finance');await act('expense');await fill('reference','BROWSER-DEMO');await fill('label','Learning materials');await select('category','Supplies');await fill('date',today);await fill('amount','129.90');await select('versionId',financial.version_id);await submit();assert.match(await page.locator('.award-kpis').last().innerText(),/129.90/);
 await tab('Governance');await act('control');await fill('title','Procurement check');await select('severity','High');await select('owner',U);await fill('due',END);await fill('policy','Procurement policy');await fill('mitigation','Review evidence independently.');await select('versionId',delivery.version_id);await submit();
 await act('indicator');await fill('title','Learners reached');await select('owner',U);await fill('unit','people');await fill('target','20');await fill('actual','12');await select('versionId',delivery.version_id);await submit();
 await switchTo('northreview');await tab('Obligations');for(const o of s.awardView(U,T,G).award.obligations)await review('obligation-review',o.id);await tab('Finance');await review('expense-review',s.awardView(U,T,G).award.expenses[0].id);
 await page.evaluate(()=>window.scrollTo(0,0));await page.screenshot({path:join(tmpdir(),'grantlattice-phase3-finance.png'),fullPage:true});
 await tab('Governance');await review('control-review',s.awardView(U,T,G).award.controls[0].id);await review('indicator-review',s.awardView(U,T,G).award.indicators[0].id);
 await switchTo('northstar');await tab('Reports');await act('report-freeze');await fill('title','Final delivery report');await check('final');await submit();const rid=s.awardView(U,T,G).award.reports[0].id;
 await switchTo('northreview');await tab('Reports');await review('report-review',rid);await switchTo('northstar');await tab('Reports');await act('report-export',rid);await page.getByText('REVIEWED REPORT - HUMAN APPROVED',{exact:true}).waitFor();let dl=page.waitForEvent('download');await click('[data-award-download=""]');assert.equal((await dl).suggestedFilename(),'GrantLattice-report-v1.json');dl=page.waitForEvent('download');await click('[data-award-download="csv"]');assert.equal((await dl).suggestedFilename(),'GrantLattice-report-v1.csv');dl=page.waitForEvent('download');await click('[data-award-download="md"]');assert.equal((await dl).suggestedFilename(),'GrantLattice-report-v1.md');await click('.dialog [data-action="close-dialog"]');
 await page.evaluate(()=>window.scrollTo(0,0));await page.screenshot({path:join(tmpdir(),'grantlattice-phase3-reports.png'),fullPage:true});
 await act('closeout',rid);await fill('notes','Demo closeout and funds disposition confirmed.');await check('confirmed');await submit();assert.equal(s.awardView(U,T,G).award.status,'Closed');await tab('History');await act('audit-export');dl=page.waitForEvent('download');await click('[data-award-download]');assert.match((await dl).suggestedFilename(),/GrantLattice-award-audit-r\d+\.json/);assert.deepEqual(errors,[]);console.log('Phase 3 browser journey passed: award setup, independent activation, obligation evidence, finance, controls, indicators, report approval and export, closeout and audit download.');
}catch(e){console.error(e,await page.locator('body').innerText().catch(()=>''));await page.screenshot({path:join(tmpdir(),'grantlattice-phase3-error.png'),fullPage:true});process.exitCode=1;}finally{await browser.close();await new Promise(r=>server.close(r));s.close();}
