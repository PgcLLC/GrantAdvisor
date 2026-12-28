import {createRequire} from 'node:module';
import {createStore} from '../packages/domain/store.mjs';
import {makeServer} from '../apps/api/server.mjs';
import assert from 'node:assert/strict';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
const require=createRequire(import.meta.url);
const {chromium}=require(process.env.GRANTLATTICE_PLAYWRIGHT_MODULE||"playwright");
const s=createStore(),U='u-north',T='tenant-north',G='g-n-1';
const upload=(filename,category,content)=>s.uploadDocument(U,T,{filename,mime:'text/plain',category,contentBase64:Buffer.from(content).toString('base64')});
upload('organization.txt','Organization profile','Mission: Improve access to education.\nProgram: Digital literacy and youth mentorship.');
for(const f of s.facts(U,T))s.reviewFact(U,T,f.id,{decision:'verified'});
upload('guidance.txt','Funder guidance','Required: Describe your project plan.\nWord limit: maximum 100 words for the executive summary.\nOptional: Include a partnership description.');
const server=makeServer(s);await new Promise(r=>server.listen(0,'127.0.0.1',r));const browser=await chromium.launch({...(process.env.GRANTLATTICE_CHROME_PATH?{executablePath:process.env.GRANTLATTICE_CHROME_PATH}:{}),headless:true,args:['--no-sandbox']});
const page=await browser.newPage({viewport:{width:1440,height:1000},acceptDownloads:true});let errors=[];page.on('pageerror',e=>{errors.push(e.message);console.log('PAGE ERROR',e.message)});page.on('console',e=>console.log('CONSOLE',e.text()));page.on('response',async r=>{if(r.status()>=400)console.log('HTTP',r.status(),r.url(),await r.text().catch(()=>''))});await page.addInitScript(()=>{document.addEventListener('invalid',e=>console.log('INVALID',e.target.name,e.target.validationMessage),true);document.addEventListener('submit',e=>console.log('SUBMIT',e.target.id),true);});const base='http://127.0.0.1:'+server.address().port;
const waitToast=async str=>{await page.locator('#toast').filter({hasText:str}).waitFor();};
const click=async sel=>page.locator(sel).click();
const fill=async (sel,x)=>page.locator(sel).fill(x);
const open=async who=>{await click('[data-login="'+who+'"]');await click('[data-nav="Proposal Studio"]');await click('[data-proposal-open="'+G+'"]');};
const tab=async t=>click('[data-studio-tab="'+t+'"]');
try{
 await page.goto(base);await open('northstar');await click('[data-proposal-start]');await page.locator('#proposal-section-form').waitFor();
 await tab('Requirements');await click('[data-extract-guidance]');await page.locator('#guidance-doc').selectOption({index:1});await click('#extract-guidance-form button[type=submit]');await waitToast('Proposed requirements added');
 assert.equal(await page.locator('[data-edit-requirement]').count(),3);
 await tab('Draft');await page.locator('[name=factId]').first().check();await click('[data-proposal-generate="local"]');await page.getByRole('dialog',{name:'Draft suggestion'}).waitFor();await click('[data-apply-suggestion]');assert.match(await page.locator('#proposal-text').inputValue(),/INPUT REQUIRED/);await page.screenshot({path:join(tmpdir(),'grantlattice-phase2-draft.png'),fullPage:true}); 
 await fill('#proposal-text','Proposed activities directly support the verified organizational mission.');await page.locator('[name=humanReviewed]').check();await click('#proposal-section-form button[type=submit]');await waitToast('Section saved');
 for(const key of ['need','activities','outcomes','budget']){await click('[data-section-key="'+key+'"]');await fill('#proposal-text','We will plan and evaluate the proposed activities with independent oversight.');await page.locator('[name=humanReviewed]').check();await click('#proposal-section-form button[type=submit]');await page.locator('[data-section-key="'+key+'"] .tag').filter({hasText:'Reviewed'}).waitFor();}
 await tab('Budget');await click('[data-add-budget]');await fill('#budget-label','Learning materials');await page.locator('#budget-category').selectOption('Supplies');await fill('#budget-quantity','10');await fill('#budget-unit','12.99');await click('#budget-line-form button.primary');await waitToast('Budget line saved');assert.ok((await page.locator('.budget-totals').innerText()).includes('$129.90'));await click('[data-budget-confirm]');await click('[data-confirm-budget]');await waitToast('Budget review confirmed');
 await tab('Draft');await click('[data-section-key="budget"]');await page.locator('[name=humanReviewed]').check();await click('#proposal-section-form button[type=submit]');await page.locator('[data-section-key="budget"] .tag').filter({hasText:'Reviewed'}).waitFor();
 await tab('Requirements');const requirements=s.proposalView(U,T,G).proposal.requirements;
 for(const r of requirements){await click('[data-edit-requirement="'+r.id+'"]');await page.locator('#r-state').selectOption('confirmed');await page.locator('#r-section').selectOption(r.kind==='word_limit'?'summary':'activities');await fill('#r-note','Mapped and reviewed this exact source requirement.');await page.locator('[name=met]').check();await click('#requirement-form button.primary');await page.locator('#requirement-form').waitFor({state:'detached',timeout:5000});}
 await click('[data-guidance-confirm]');await click('[data-confirm-guidance]');await waitToast('Guidance review confirmed');await tab('Review & export');await page.screenshot({path:join(tmpdir(),'grantlattice-phase2-review.png'),fullPage:true});
 if(!(await page.locator('[data-freeze-proposal]').isEnabled()))throw Error('Readiness blockers: '+await page.locator('.readiness-list').innerText());
 await click('[data-freeze-proposal]');await click('[data-confirm-freeze]');await waitToast('Version frozen');
 await click('.topbar [data-action="logout"]');await open('northreview');await tab('Review & export');await click('[data-review-proposal]');for(const n of ['contentChecked','requirementsChecked','budgetChecked'])await page.locator('[name="'+n+'"]').check();await fill('#review-notes','Reviewed the exact narrative, requirements and budget.');await click('#proposal-review-form button.primary');await waitToast('Independent decision recorded');
 await click('.topbar [data-action="logout"]');await open('northstar');await tab('Review & export');await click('[data-authorize-proposal]');await fill('#decision-notes','Approved exact version for external submission.');await page.locator('[name=confirmed]').check();await click('#proposal-authorize-form button.primary');await waitToast('Exact version authorized');
 await click('[data-export-version]');await page.getByText('AUTHORIZED VERSION',{exact:true}).waitFor();const dl=page.waitForEvent('download');await click('[data-download-proposal]');assert.equal((await dl).suggestedFilename(),'GrantLattice-proposal-v1.md');await click('.dialog [data-action=close-dialog]');
 await click('[data-record-submission]');await fill('#receipt','DEMO-EXTERNAL-001');const date=new Date(Date.now()-new Date().getTimezoneOffset()*60000).toISOString().slice(0,16);await fill('#submission-time',date);await page.locator('[name=confirmed]').check();await click('#proposal-submission-form button.primary');await waitToast('External submission recorded');assert.equal(s.proposalView(U,T,G).proposal.workflow,'Submitted');await page.getByText('DEMO-EXTERNAL-001',{exact:true}).waitFor();
 assert.deepEqual(errors,[]);console.log('Browser workflow passed: proposal, guidance, local evidence suggestion, narrative, budget, requirement reviews, independent review, authorization, download, external receipt.'); 
}catch(e){console.error(e,await page.locator('body').innerText().catch(()=>''));await page.screenshot({path:join(tmpdir(),'grantlattice-phase2-browser-error.png'),fullPage:true});process.exitCode=1;}finally{await browser.close();await new Promise(r=>server.close(r));s.close();}
