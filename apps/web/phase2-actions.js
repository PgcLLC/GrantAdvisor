export function attachPhase2Actions({state,studio,api,base,refresh,render,notify,dialog,esc,btn}){
  const path=()=>base()+'/grants/'+state.studioGrant+'/proposal';
  const close=()=>document.querySelector('.dialog-backdrop')?.remove();
  const revision=()=>state.proposalDetail.proposal.revision;
  const versionId=()=>state.proposalDetail.activeVersion.id;
  const form=()=>document.querySelector('#proposal-section-form');
  let suggestion=null,exported=null;
  const update=async(action,method,body,message)=>{state.proposalDetail=await api(path()+action,method,body);close();await refresh();render();notify(message);};
  const confirm=(title,content,attribute,label='Confirm')=>dialog(title,'<p>'+esc(content)+'</p>'+btn(label,attribute,true));
  async function generate(mode,consent=false){
    const f=new FormData(form()),sectionKey=f.get('sectionKey');
    const result=await api(path()+'/sections/'+sectionKey+'/generate','POST',{revision:revision(),factIds:f.getAll('factId'),mode,externalConsent:consent});
    suggestion={...result,sectionKey};close();dialog('Draft suggestion','<p>Review the text and source references before applying. Missing input must be resolved. This is not an approved application.</p><pre class="text-preview">'+esc(result.content)+'</pre><div class="citation-aliases">'+result.citationMap.map(c=>'<span>'+esc(c.alias+': '+c.filename+' v'+c.version+' line '+c.line)+'</span>').join('')+'</div>'+btn('Apply to editor','data-apply-suggestion',true));
  }
  const download=(name,content,type)=>{const url=URL.createObjectURL(new Blob([content],{type})),a=document.createElement('a');a.href=url;a.download=name;document.body.append(a);a.click();a.remove();setTimeout(()=>URL.revokeObjectURL(url),1000);};
  const currency=(n,c)=>new Intl.NumberFormat('en-US',{style:'currency',currency:c,minimumFractionDigits:2}).format(n/100);
  function markdown(v){return ['# '+v.grant.title,v.designation,'Frozen version '+v.version+' | SHA-256 '+v.contentHash,'Funder: '+v.grant.funder,'Source: '+v.grant.source_kind+' | Deadline: '+(v.grant.deadline||'Not stated'),'Source URL: '+(v.grant.source_url||'Not provided'),...v.sections.flatMap(s=>['## '+s.title,s.content,'Evidence references: '+s.citationMap.map(c=>c.alias+' = '+c.id).join(', '),'Linked fact IDs: '+s.factIds.join(', ')]),'## Requirements',...v.requirements.map(r=>'- '+r.clause+' ('+r.filename+' v'+r.sourceVersion+', line '+r.line+'; '+r.state+'; '+r.coverage+') '+r.note),'## Budget',...v.budget.lines.map(l=>'- '+l.label+': '+currency(l.totalCents,v.grant.currency)+' ('+l.source+')'),'Requested: '+currency(v.budget.requestedCents,v.grant.currency),'Cost share: '+currency(v.budget.costShareCents,v.grant.currency),'## Source fingerprints',JSON.stringify(v.sourceReferences,null,2),...(v.submission?['## Recorded external submission','Receipt: '+v.submission.receipt,'Submitted: '+v.submission.submittedAt,'Recorded by: '+v.submission.actor]:[])].join('\n\n');}
  function csv(v){const q=x=>'"'+String(x).replace(/^[=+\-@\t\r]/,"'$&").replaceAll('"','""')+'"';return [['Version','Designation','Currency','Label','Category','Quantity','Unit amount','Source','Total'],...v.budget.lines.map(l=>[v.version,v.designation,v.grant.currency,l.label,l.category,l.quantity,(l.unitCents/100).toFixed(2),l.source,(l.totalCents/100).toFixed(2)])].map(row=>row.map(q).join(',')).join('\r\n');}
  const keys=['proposalOpen','proposalBack','proposalStart','studioTab','sectionKey','proposalGenerate','confirmExternal','applySuggestion','extractGuidance','addRequirement','editRequirement','guidanceConfirm','confirmGuidance','addBudget','editBudget','deleteBudget','confirmDeleteBudget','budgetConfirm','confirmBudget','freezeProposal','confirmFreeze','reviewProposal','authorizeProposal','reopenProposal','recordSubmission','exportVersion','downloadProposal','downloadBudget','downloadSnapshot'];
  document.addEventListener('click',async e=>{
    const el=e.target.closest('button');if(!el||!keys.some(k=>k in el.dataset))return;e.stopImmediatePropagation();const d=el.dataset;try{
      if('proposalOpen' in d){state.studioGrant=d.proposalOpen;state.proposalDetail=await api(path());state.studioTab='Draft';state.sectionKey='summary';render();}
      else if('proposalBack' in d){state.studioGrant=null;state.proposalDetail=null;await refresh();render();}
      else if('proposalStart' in d)await update('','POST',{},'Proposal created.');
      else if(d.studioTab){state.studioTab=d.studioTab;render();}
      else if(d.sectionKey){state.sectionKey=d.sectionKey;render();}
      else if(d.proposalGenerate==='local'){el.disabled=true;try{await generate('local');}finally{el.disabled=false;}}
      else if(d.proposalGenerate==='external')confirm('Authorize external AI processing','Send the selected verified fact values, section title and applicable confirmed requirements to the configured OpenAI provider? Do not share confidential or personal information without appropriate permission.','data-confirm-external','Authorize and generate');
      else if('confirmExternal' in d){el.disabled=true;try{await generate('external',true);}finally{el.disabled=false;}}
      else if('applySuggestion' in d){const f=form();if(!suggestion||f.elements.sectionKey.value!==suggestion.sectionKey)throw Error('Section changed. Generate a new suggestion.');f.elements.content.value=suggestion.content;f.elements.origin.value=suggestion.origin;f.elements.citationMap.value=JSON.stringify(suggestion.citationMap.map(c=>({alias:c.alias,id:c.id})));f.querySelectorAll('[name=factId]').forEach(c=>c.checked=suggestion.citations.includes(c.value));f.elements.humanReviewed.checked=false;f.elements.content.dispatchEvent(new Event('input',{bubbles:true}));close();notify('Suggestion applied; review and save the section.');}
      else if('extractGuidance' in d)dialog('Extract requirements',studio.guidanceForm());
      else if('addRequirement' in d)dialog('Add a missed source requirement',studio.addRequirementForm());
      else if(d.editRequirement)dialog('Review requirement',studio.requirementForm(state.proposalDetail.proposal.requirements.find(r=>r.id===d.editRequirement)));
      else if('guidanceConfirm' in d)confirm('Confirm source guidance review','I reviewed the complete funder guidance, checked all extracted candidates, and added any missed requirements.','data-confirm-guidance');
      else if('confirmGuidance' in d)await update('/guidance-review','POST',{revision:revision(),confirmed:true},'Guidance review confirmed.');
      else if('addBudget' in d)dialog('Add budget line',studio.budgetForm());
      else if(d.editBudget)dialog('Edit budget line',studio.budgetForm(state.proposalDetail.budget.lines.find(l=>l.id===d.editBudget)));
      else if(d.deleteBudget)confirm('Remove budget line?','Removing the line will invalidate the current budget review.','data-confirm-delete-budget="'+esc(d.deleteBudget)+'"','Remove line');
      else if(d.confirmDeleteBudget)await update('/budget/lines/'+d.confirmDeleteBudget,'DELETE',{revision:revision()},'Budget line removed.');
      else if('budgetConfirm' in d)confirm('Confirm budget review','I verified costs, funding eligibility, cost share and limitations against the guidance.','data-confirm-budget');
      else if('confirmBudget' in d)await update('/budget/review','POST',{revision:revision(),confirmed:true},'Budget review confirmed.');
      else if('freezeProposal' in d)confirm('Freeze a review version','This saves an immutable snapshot for independent review and locks the editable draft.','data-confirm-freeze','Freeze & request review');
      else if('confirmFreeze' in d)await update('/freeze','POST',{revision:revision()},'Version frozen for independent review.');
      else if('reviewProposal' in d)dialog('Independent review',studio.reviewForm());
      else if('authorizeProposal' in d)dialog('Authorize exact version',studio.notesForm('proposal-authorize-form','Authorization notes','I authorize submission of this exact independently reviewed version.'));
      else if('reopenProposal' in d)dialog('Reopen draft',studio.notesForm('proposal-reopen-form','Reason for reopening'));
      else if('recordSubmission' in d)dialog('Record external submission','<form id="proposal-submission-form"><p>GrantLattice has not sent this application. Record the actual submission made through the funder system.</p><div class="form-group"><label for="receipt">Funder receipt / confirmation reference</label><input id="receipt" class="input" name="receipt" required></div><div class="form-group"><label for="submission-time">Actual local submission date and time</label><input id="submission-time" class="input" name="submittedAt" type="datetime-local" required></div><label class="checkbox"><input type="checkbox" name="confirmed" required> I confirm this exact approved version was submitted externally.</label><p><button class="btn primary">Record submission</button></p></form>');
      else if(d.exportVersion){exported=await api(path()+'/versions/'+d.exportVersion+'/export');dialog('Frozen version '+exported.version,'<p><strong>'+esc(exported.designation)+'</strong></p><pre class="text-preview">'+esc(markdown(exported))+'</pre><div class="actions">'+btn('Download proposal (.md)','data-download-proposal',true)+btn('Budget CSV','data-download-budget')+btn('Snapshot JSON','data-download-snapshot')+'</div>');}
      else if('downloadProposal' in d&&exported)download('GrantLattice-proposal-v'+exported.version+'.md',markdown(exported),'text/markdown');
      else if('downloadBudget' in d&&exported)download('GrantLattice-budget-v'+exported.version+'.csv',csv(exported),'text/csv');
      else if('downloadSnapshot' in d&&exported)download('GrantLattice-snapshot-v'+exported.version+'.json',JSON.stringify(exported,null,2),'application/json');
    }catch(err){notify(err.message);}
  },true);
  document.addEventListener('input',e=>{if(e.target.id==='proposal-text'){document.querySelector('#word-count').textContent=e.target.value.trim().split(/\s+/).filter(Boolean).length+' words';const f=e.target.closest('form');f.elements.humanReviewed.checked=false;}});
  document.addEventListener('change',e=>{if(e.target.name==='factId'&&e.target.closest('#proposal-section-form'))form().elements.humanReviewed.checked=false;});
  const forms=['proposal-section-form','extract-guidance-form','add-requirement-form','requirement-form','budget-line-form','proposal-review-form','proposal-authorize-form','proposal-reopen-form','proposal-submission-form'];
  document.addEventListener('submit',async e=>{
    const formId=e.target.getAttribute('id');if(!forms.includes(formId))return;e.preventDefault();e.stopImmediatePropagation();const f=new FormData(e.target),submit=e.target.querySelector('button.primary[type=submit],button.primary:not([type])');if(submit)submit.disabled=true;const rev=revision(),checked=n=>f.get(n)==='on';try{
      switch(formId){
        case 'proposal-section-form':await update('/sections/'+f.get('sectionKey'),'PATCH',{revision:rev,content:f.get('content'),factIds:f.getAll('factId'),citationMap:JSON.parse(f.get('citationMap')),origin:f.get('origin'),humanReviewed:checked('humanReviewed')},'Section saved.');break;
        case 'extract-guidance-form':case 'add-requirement-form':{const [documentId,vid]=f.get('document').split(':');await update(formId==='extract-guidance-form'?'/extract':'/requirements','POST',{revision:rev,documentId,versionId:vid,line:Number(f.get('line'))},'Proposed requirements added.');break;}
        case 'requirement-form':await update('/requirements/'+f.get('id'),'PATCH',{revision:rev,state:f.get('state'),kind:f.get('kind'),mandatory:checked('mandatory'),wordLimit:f.get('wordLimit')?Number(f.get('wordLimit')):null,sectionKey:f.get('sectionKey'),attachmentVersionId:f.get('attachmentVersionId')||null,note:f.get('note'),coverage:checked('met')?'met':'pending',factIds:f.getAll('factId')},'Requirement review saved.');break;
        case 'budget-line-form':{const cost=f.get('unitCost').trim();if(!/^\d+(?:\.\d{1,2})?$/.test(cost))throw Error('Use a decimal amount with no more than two decimal places.');const [whole,frac='']=cost.split('.');const unitCents=Number(whole)*100+Number(frac.padEnd(2,'0'));await update('/budget/lines','POST',{revision:rev,lineId:f.get('lineId')||undefined,label:f.get('label'),category:f.get('category'),quantity:Number(f.get('quantity')),unitCents,source:f.get('source')},'Budget line saved.');break;}
        case 'proposal-review-form':await update('/review','POST',{versionId:versionId(),decision:f.get('decision'),notes:f.get('notes'),contentChecked:checked('contentChecked'),requirementsChecked:checked('requirementsChecked'),budgetChecked:checked('budgetChecked')},'Independent decision recorded.');break;
        case 'proposal-authorize-form':await update('/authorize','POST',{versionId:versionId(),notes:f.get('notes'),confirmed:checked('confirmed')},'Exact version authorized.');break;
        case 'proposal-reopen-form':await update('/reopen','POST',{versionId:versionId(),notes:f.get('notes')},'Draft reopened; prior version is historical.');break;
        case 'proposal-submission-form':await update('/submission','POST',{versionId:versionId(),receipt:f.get('receipt'),submittedAt:new Date(f.get('submittedAt')).toISOString(),confirmed:checked('confirmed')},'External submission recorded.');break;
      }
    }catch(err){notify(err.message);}finally{if(submit)submit.disabled=false;}
  },true);
}
