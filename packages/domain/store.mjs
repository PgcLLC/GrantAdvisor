import { createConsultingModule } from './consulting.mjs';
import { DatabaseSync } from 'node:sqlite';
import { randomBytes, randomUUID, scryptSync, timingSafeEqual, createHash } from 'node:crypto';
import { readFileSync, mkdirSync } from 'node:fs';
import { dirname } from 'node:path';
import { HttpError, requirePermission, validateTransition, requiredString, isGrantScopeActive } from './policy.mjs';
import { createDocumentModule, localKey } from './documents.mjs';
import { createFundingModule, migrateOpportunitySchema } from './funding.mjs';
import { matchOpportunity } from './matching.mjs';
import { createProposalModule } from './proposals.mjs';
import { createAwardModule } from './awards.mjs';
import { createModelAdapter } from './proposal-ai.mjs';

const now = () => new Date().toISOString();
const hash = (s) => createHash('sha256').update(s).digest('hex');
const id = () => randomUUID();
function passwordHash(password, salt=randomBytes(16).toString('hex')){return salt+':'+scryptSync(password,salt,64).toString('hex');}
function verifyPassword(password,saved){const [salt,hex]=saved.split(':');const a=Buffer.from(passwordHash(password,salt).split(':')[1],'hex');return timingSafeEqual(a,Buffer.from(hex,'hex'));}
const DEMO_PERSONAS = [
  ['u-north','northstar@demo.grantlattice.test','Maya Chen',null],
  ['u-horizon','horizon@demo.grantlattice.test','Jordan Ellis',null],
  ['u-viewer','reviewer@demo.grantlattice.test','Morgan Reed',null],
  ['u-andrea','andrea@demo.grantlattice.test','Andrea','consultant'],
  ['u-ops','ops@demo.grantlattice.test','Operations','operator']
];
export const DEMO_PASSWORD='GrantLattice-demo-2026!';
const opportunities = [
  ['opp-01','Community Resilience Initiative','Cedar Foundation','Community development','United States',250000,'2027-02-16','Nonprofit','Support community-led resilience, local infrastructure and equitable access.'],
  ['opp-02','Youth Opportunity Fund','Aster Giving Trust','Education','United States',125000,'2027-01-28','Nonprofit','Expand youth learning, mentorship and career readiness programs.'],
  ['opp-03','Healthy Neighborhoods Grant','Marigold Community Fund','Health','United States',180000,'2027-03-05','Nonprofit','Improve access to community health and preventative services.'],
  ['opp-04','Climate Action & Adaptation','Evergreen Partnership','Environment','United States',400000,'2027-02-11','Nonprofit','Fund climate adaptation, community preparedness and environmental projects.'],
  ['opp-05','Innovation for Inclusion','Juniper Impact Fund','Social impact','United States',90000,'2027-03-19','Nonprofit','Test new inclusive service delivery approaches and measure outcomes.'],
  ['opp-06','Digital Skills & Access','Cobalt Learning Trust','Education','United States',75000,'2027-01-22','Nonprofit','Improve digital literacy and access to educational technology.'],
  ['opp-07','Social Enterprise Innovation','Mosaic Impact Foundation','Innovation','United States',150000,'2027-04-10','Small business','Pilot innovative solutions to community challenges.'],
  ['opp-08','Arts for Community','Willow Arts Trust','Arts & culture','United States',45000,'2027-03-30','Nonprofit','Support participatory creative projects with local partners.']
];
export function createStore(filename=':memory:',{seed=true,sourceRequest,modelAdapter=createModelAdapter()}={}){
  if(filename!==':memory:') mkdirSync(dirname(filename),{recursive:true});
  const db = new DatabaseSync(filename);
  db.exec(readFileSync(new URL('./schema.sql',import.meta.url),'utf8'));
  migrateOpportunitySchema(db);
  db.exec(readFileSync(new URL('./phase1-schema.sql',import.meta.url),'utf8'));
  db.exec(readFileSync(new URL('./phase2-schema.sql',import.meta.url),'utf8'));
  db.exec(readFileSync(new URL('./phase3-schema.sql',import.meta.url),'utf8'));
  db.exec(readFileSync(new URL('./phase4-schema.sql',import.meta.url),'utf8'));
  const run=(sql,...params)=>db.prepare(sql).run(...params);
  const one=(sql,...params)=>db.prepare(sql).get(...params);
  const all=(sql,...params)=>db.prepare(sql).all(...params);
  const tx=(fn)=>{db.exec('BEGIN IMMEDIATE');try{const r=fn();db.exec('COMMIT');return r;}catch(e){db.exec('ROLLBACK');throw e;}};
  if(seed) tx(()=>{
    if(one('SELECT id FROM users LIMIT 1'))return;
    for(const [uid,email,name,role] of DEMO_PERSONAS)run('INSERT INTO users VALUES(?,?,?,?,?)',uid,email,name,passwordHash(DEMO_PASSWORD),role);
    run('INSERT INTO tenants(id,name,legal_type,geography,mission) VALUES(?,?,?,?,?)','tenant-north','Northstar Community Initiative','Nonprofit','United States','Expand opportunity and community resilience through education, health and neighborhood programs.');
    run('INSERT INTO tenants(id,name,legal_type,geography,mission) VALUES(?,?,?,?,?)','tenant-horizon','Horizon Social Ventures','Small business','United States','Build inclusive innovation and sustainable local enterprises.');
    for(const m of [['tenant-north','u-north','owner'],['tenant-horizon','u-horizon','owner'],['tenant-north','u-viewer','viewer']])run('INSERT INTO memberships VALUES(?,?,?)',...m);
    for(const o of opportunities)run('INSERT INTO opportunities(id,title,funder,sector,geography,amount,currency,deadline,applicant_type,description,source_kind,status) VALUES(?,?,?,?,?,?,?,?,?,?,?,?)',...o.slice(0,6),'USD',...o.slice(6),'synthetic','Open');
    for(const [gid,tid,oid,stage] of [['g-n-1','tenant-north','opp-01','Drafting'],['g-n-2','tenant-north','opp-02','In review'],['g-n-3','tenant-north','opp-03','Pursuing'],['g-n-4','tenant-north','opp-04','Evaluating'],['g-h-1','tenant-horizon','opp-07','Saved']])run('INSERT INTO grants VALUES(?,?,?,?,?)',gid,tid,oid,stage,now());
  });
  // Idempotent add-on accounts for independent Phase 2 review, including existing Phase 0/1 databases.
  if(seed)tx(()=>{for(const [uid,email,name,tenant] of [['u-north-review','northreview@demo.grantlattice.test','Sofia Grant','tenant-north'],['u-horizon-review','horizonreview@demo.grantlattice.test','Riley Park','tenant-horizon']]){if(!one('SELECT id FROM users WHERE id=?',uid))run('INSERT INTO users VALUES(?,?,?,?,?)',uid,email,name,passwordHash(DEMO_PASSWORD),null);if(one('SELECT id FROM tenants WHERE id=?',tenant))run('INSERT OR IGNORE INTO memberships VALUES(?,?,?)',tenant,uid,'reviewer');}});
  function audit(actor,tenant,action,resource,metadata={}){run('INSERT INTO audit_events VALUES(?,?,?,?,?,?,?)',id(),tenant,actor,action,resource,now(),JSON.stringify(metadata));}
  function login(email,password){
    const user=one('SELECT * FROM users WHERE email=?',typeof email==='string'?email.toLowerCase():'');
    if(!user || typeof password!=='string' || password.length>256 || !verifyPassword(password,user.password_hash))throw new HttpError(401,'INVALID_CREDENTIALS','Incorrect email or password.');
    const token = randomBytes(32).toString('base64url');run('INSERT INTO sessions VALUES(?,?,?)',hash(token),user.id,new Date(Date.now()+8*3600000).toISOString());
    return {token,user:account(user.id)};
  }
  function authenticate(token){if(!token)return null;const s=one('SELECT user_id,expires_at FROM sessions WHERE token_hash=?',hash(token));return s&&Date.parse(s.expires_at)>Date.now()?account(s.user_id):null;}
  function account(uid){const u=one('SELECT id,email,name,platform_role FROM users WHERE id=?',uid);if(!u)return null;return {...u,memberships:all('SELECT t.id,t.name,m.role FROM memberships m JOIN tenants t ON t.id=m.tenant_id WHERE m.user_id=? ORDER BY t.name',uid)};}
  function membership(uid,tid,perm='workspace.read'){const m=one('SELECT role FROM memberships WHERE user_id=? AND tenant_id=?',uid,tid);if(!m)throw new HttpError(404,'NOT_FOUND','Workspace not found.');requirePermission(m.role,perm);return m.role;}
  function platform(uid,perm){const u=one('SELECT platform_role FROM users WHERE id=?',uid);requirePermission(u?.platform_role,perm);}
  const encryptionKey=localKey(filename);
  const documents=createDocumentModule({one,all,run,tx,membership,audit,key:encryptionKey});
  const funding=createFundingModule({one,all,run,tx,membership,audit,request:sourceRequest});
  const proposals=createProposalModule({one,all,run,tx,membership,audit,documents,key:encryptionKey,modelAdapter});
  const awards=createAwardModule({one,all,run,tx,membership,audit,documents,proposals,key:encryptionKey});
  const {readConsultingDocument:internalScopedRead,...publicDocuments}=documents;
  const consulting=createConsultingModule({one,all,run,tx,membership,platform,audit,documents,proposals,awards,key:encryptionKey});
  function organization(uid,tid){membership(uid,tid);return one('SELECT * FROM tenants WHERE id=?',tid);}
  function updateOrganization(uid,tid,body){membership(uid,tid,'organization.write');const name=requiredString(body.name,'Organization name',120),mission=requiredString(body.mission,'Mission',1500),geography=requiredString(body.geography,'Geography',120),legalType=requiredString(body.legal_type,'Organization type',60);if(!Number.isInteger(body.version))throw new HttpError(422,'INVALID_INPUT','Version is required.');return tx(()=>{const result=run('UPDATE tenants SET name=?,mission=?,geography=?,legal_type=?,version=version+1 WHERE id=? AND version=?',name,mission,geography,legalType,tid,body.version);if(!result.changes)throw new HttpError(409,'VERSION_CONFLICT','Organization changed. Refresh and try again.');audit(uid,tid,'organization.updated',tid);return organization(uid,tid);});}
  function grants(uid,tid){membership(uid,tid);return all('SELECT g.id,g.stage,g.created_at,o.id AS opportunity_id,o.title,o.funder,o.sector,o.deadline,o.amount,o.currency,o.source_kind FROM grants g JOIN opportunities o ON o.id=g.opportunity_id WHERE g.tenant_id=? ORDER BY o.deadline',tid);}
  function catalog(uid,tid){const org=organization(uid,tid),role=membership(uid,tid);const facts=role==='viewer'?[]:documents.verifiedFacts(tid);return all('SELECT * FROM opportunities ORDER BY deadline IS NULL, deadline').map(o=>{const match=matchOpportunity(org,facts,o);return {...o,saved:!!one('SELECT 1 FROM grants WHERE tenant_id=? AND opportunity_id=?',tid,o.id),watched:!!one('SELECT 1 FROM opportunity_watches WHERE tenant_id=? AND opportunity_id=?',tid,o.id),eligibility:match.eligibility,match,stale:o.source_kind==='grants.gov'&&(!o.last_checked_at||Date.now()-Date.parse(o.last_checked_at)>48*3600000)};});}
  function saveGrant(uid,tid,oid){membership(uid,tid,'grants.write');if(!one('SELECT id FROM opportunities WHERE id=?',oid))throw new HttpError(404,'NOT_FOUND','Opportunity not found.');return tx(()=>{const existing=one('SELECT id,stage FROM grants WHERE tenant_id=? AND opportunity_id=?',tid,oid);if(existing)return {...existing,created:false};const gid=id();run('INSERT INTO grants VALUES(?,?,?,?,?)',gid,tid,oid,'Saved',now());audit(uid,tid,'grant.saved',gid);return {id:gid,stage:'Saved',created:true};});}
  function moveGrant(uid,tid,gid,stage){membership(uid,tid,'grants.write');return tx(()=>{const g=one('SELECT stage FROM grants WHERE tenant_id=? AND id=?',tid,gid);if(!g)throw new HttpError(404,'NOT_FOUND','Grant not found.');validateTransition(g.stage,stage);run('UPDATE grants SET stage=? WHERE tenant_id=? AND id=?',stage,tid,gid);audit(uid,tid,'grant.transitioned',gid,{from:g.stage,to:stage});return {id:gid,stage};});}
  function requestEnquiry(uid,tid,body){membership(uid,tid,'services.share');const service=requiredString(body.service,'Service',100),message=requiredString(body.message,'Message',1500);if(body.consent!==true)throw new HttpError(422,'CONSENT_REQUIRED','Confirm sharing with Andrea before sending.');const grantId=body.grantId||null;if(grantId&&!one('SELECT 1 FROM grants WHERE tenant_id=? AND id=?',tid,grantId))throw new HttpError(404,'NOT_FOUND','Grant not found.');return tx(()=>{const eid=id(),cid='u-andrea';run('INSERT INTO enquiries VALUES(?,?,?,?,?,?,?,?,?,?)',eid,tid,uid,cid,service,message,'New',grantId,now(),now());if(grantId)run('INSERT INTO engagement_access_grants(id,enquiry_id,tenant_id,grant_id,consultant_id,scope,granted_at,expires_at) VALUES(?,?,?,?,?,?,?,?)',id(),eid,tid,grantId,cid,'grant_summary',now(),new Date(Date.now()+30*86400000).toISOString());audit(uid,tid,'consulting.enquiry.created',eid,{sharedGrant:!!grantId});return {id:eid,status:'New'};});}
  function customerEnquiries(uid,tid){membership(uid,tid);return all('SELECT e.id,e.service,e.message,e.status,e.created_at,e.grant_id,a.id AS access_id,a.revoked_at,a.expires_at FROM enquiries e LEFT JOIN engagement_access_grants a ON e.id=a.enquiry_id WHERE e.tenant_id=? ORDER BY e.created_at DESC',tid);}
  function consultantEnquiries(uid){platform(uid,'consulting.read');return all('SELECT e.id,e.service,e.message,e.status,e.created_at,t.name AS organization,u.name AS contact,a.id AS access_id,a.revoked_at,a.expires_at FROM enquiries e JOIN tenants t ON e.tenant_id=t.id JOIN users u ON e.customer_id=u.id LEFT JOIN engagement_access_grants a ON e.id=a.enquiry_id WHERE e.consultant_id=? ORDER BY e.created_at DESC',uid);}
  function consultantGrant(uid,accessId){platform(uid,'consulting.read');const a=one('SELECT * FROM engagement_access_grants WHERE id=? AND consultant_id=?',accessId,uid);if(!isGrantScopeActive(a)||one("SELECT 1 FROM consulting_cases WHERE enquiry_id=? AND status IN ('Completed','Declined','Cancelled')",a.enquiry_id))throw new HttpError(404,'NOT_FOUND','Shared grant unavailable.');const g=one('SELECT g.id,g.stage,o.title,o.funder,o.amount,o.currency,o.deadline FROM grants g JOIN opportunities o ON g.opportunity_id=o.id WHERE g.tenant_id=? AND g.id=?',a.tenant_id,a.grant_id);if(!g)throw new HttpError(404,'NOT_FOUND','Shared grant unavailable.');audit(uid,a.tenant_id,'consulting.grant_summary.viewed',a.grant_id);return g;}
  function revokeAccess(uid,tid,accessId){membership(uid,tid,'services.share');return tx(()=>{const a=one('SELECT * FROM engagement_access_grants WHERE tenant_id=? AND id=?',tid,accessId);if(!a)throw new HttpError(404,'NOT_FOUND','Access grant not found.');if(!a.revoked_at){run('UPDATE engagement_access_grants SET revoked_at=? WHERE id=? AND tenant_id=?',now(),accessId,tid);audit(uid,tid,'consulting.access.revoked',accessId);}return {revoked:true};});}
  function changeEnquiry(uid,eid,status){platform(uid,'consulting.write');const transitions={New:['Triaged','Declined'],Triaged:['Qualified','Declined'],Qualified:['Accepted','Declined'],Accepted:['In delivery','Cancelled'],'In delivery':['Completed','Cancelled']};return tx(()=>{const e=one('SELECT * FROM enquiries WHERE id=? AND consultant_id=?',eid,uid);if(!e)throw new HttpError(404,'NOT_FOUND','Enquiry not found.');if(one('SELECT id FROM consulting_cases WHERE enquiry_id=?',eid))throw new HttpError(409,'CASE_WORKFLOW','Use the controlled Phase 4 consulting case workflow.');if(!transitions[e.status]?.includes(status))throw new HttpError(409,'INVALID_TRANSITION','Invalid enquiry transition.');run('UPDATE enquiries SET status=? WHERE id=? AND consultant_id=?',status,eid,uid);if(['Completed','Declined','Cancelled'].includes(status))run('UPDATE engagement_access_grants SET revoked_at=? WHERE enquiry_id=? AND revoked_at IS NULL',now(),eid);audit(uid,e.tenant_id,'consulting.enquiry.updated',eid,{status});return {id:eid,status};});}
  function ops(uid){platform(uid,'operations.read');const source=funding.sourceState();return {tenants:one('SELECT count(*) AS n FROM tenants').n,users:one('SELECT count(*) AS n FROM users').n,syntheticOpportunities:source.syntheticCount,liveOpportunities:source.liveCount,auditEvents:one('SELECT count(*) AS n FROM audit_events').n,providers:{funding:source.lastRun?`Grants.gov — ${source.lastRun.outcome}`:'Grants.gov — not yet synced',ai:proposals.modelStatus().configured?'Configured — explicit consent required':'Not configured — local evidence composer available',billing:'Disabled',email:'Disabled',malwareScanning:'Not configured — PDF/DOCX quarantined'},database:'Local SQLite',environment:'Local development'};}
  function activity(uid,tid){membership(uid,tid);return all('SELECT a.action,a.occurred_at,u.name AS actor FROM audit_events a JOIN users u ON u.id=a.actor_id WHERE a.tenant_id=? ORDER BY a.occurred_at DESC LIMIT 20',tid);}
  return {db,login,authenticate,logout:(token)=>token&&run('DELETE FROM sessions WHERE token_hash=?',hash(token)),account,organization,updateOrganization,catalog,grants,saveGrant,moveGrant,requestEnquiry,customerEnquiries,consultantEnquiries,consultantGrant,revokeAccess,changeEnquiry,ops,activity,...publicDocuments,...funding,...proposals,...awards,...consulting,close:()=>db.close()};
}
