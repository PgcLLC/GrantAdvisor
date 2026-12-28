import {existsSync} from 'node:fs';
import {resolve} from 'node:path';
import {createStore} from '../packages/domain/store.mjs';
import {U,T,G,START,END,today,shift,setupAward,activate,readyReports,cmd} from '../tests/fixtures/award.mjs';
const filename=resolve('data/phase3-demo.sqlite');
if(existsSync(filename)||existsSync(filename+'.key'))throw Error('The walkthrough database already exists. Existing data was not changed.');
const s=createStore(filename);try{
const f=setupAward(s);activate(s);readyReports(s,f);
cmd(s,'expense',{reference:'DEMO-TXN-REVIEW',label:'Additional workshop supplies',category:'Supplies',date:today,cents:4575,currency:'USD',versionId:f.financial.version_id});
cmd(s,'control',{title:'Final financial reconciliation',severity:'Medium',owner:U,due:shift(25),mitigation:'Obtain and independently review final finance documentation.',policy:'Demo finance policy'});
cmd(s,'indicator',{title:'Participant follow-up survey',owner:U,unit:'responses',baseline:null,target:10,actual:null,from:START,to:END});
cmd(s,'report-freeze',{title:'Fictional interim award report',from:START,to:today,notes:'Fictional sample only. Pending expenses, control and indicator are intentionally unresolved.'});
console.log('Created separate fictional award walkthrough:',filename);console.log('Use PORT=4174 and GRANTLATTICE_DB=data/phase3-demo.sqlite to start it. No existing workspace data was changed.');
}finally{s.close();}
