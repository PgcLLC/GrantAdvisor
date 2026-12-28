import {existsSync} from 'node:fs';
import {resolve} from 'node:path';
import {createStore} from '../packages/domain/store.mjs';
import {U,T,H,HUSER,G,today,shift,leadBody,quoteBody,createActiveCase,cmd,qualify} from '../tests/fixtures/consulting.mjs';
const filename=resolve('data/phase4-demo.sqlite');
if(existsSync(filename)||existsSync(filename+'.key'))throw Error('The walkthrough database already exists. No existing data was changed.');
const s=createStore(filename);
try{
 const {cid}=createActiveCase(s,{message:'Fictional Northstar proposal review: improve requirement coverage and evidence clarity.'});
 cmd(s,cid,'task-add',{title:'Client reviews recommendations',owner:'Client',due:shift(12),description:'Fictional task, review the most recent memo.'});
 cmd(s,cid,'deliverable-submit',{title:'Proposal readiness review memo',content:'Fictional deliverable: strengthen the requirement matrix, verify claims, and review the budget narrative before submission.'});
 let v=cmd(s,cid,'invoice-create',{reference:'DEMO-INV-001',description:'Manual deposit record (fictional)',cents:60000,due:shift(14),confirmed:true});
 cmd(s,cid,'payment-record',{id:v.invoices[0].id,reference:'DEMO-RECEIPT-001',cents:25000,date:today,confirmed:true});
 cmd(s,cid,'follow-up',{date:shift(3),notes:'Check on client review of the fictional memo.'});
 cmd(s,cid,'internal-note',{notes:'Fictional private CRM note: confirm preferred review format at next check-in.'});
 v=s.consultingCreate(U,T,leadBody({serviceId:'governance-assessment',grantId:'g-n-2',message:'Fictional Northstar governance readiness enquiry.'}));
 cmd(s,v.id,'follow-up',{date:shift(1),notes:'Review fictional enquiry and clarify scope.'});
 const horizon=s.consultingCreate(HUSER,H,leadBody({serviceId:'funding-strategy',message:'Fictional Horizon funding roadmap enquiry.',grantId:'g-h-1'}));
 qualify(s,horizon.id);
 cmd(s,horizon.id,'quote-send',quoteBody({title:'Funding strategy roadmap',scope:'Review the selected fictional funder summary and prioritize opportunities.',deliverables:'Funding roadmap and opportunity ranking.',cents:450000,currency:'BRL'}));
 console.log('Created separate fictional consulting walkthrough:',filename);
 console.log('Use PORT=4175 and GRANTLATTICE_DB=data/phase4-demo.sqlite. No existing workspace data was changed.');
}finally{s.close();}
