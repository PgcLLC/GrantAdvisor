import { randomUUID, createHash } from 'node:crypto';
import { HttpError } from './policy.mjs';
const BASE='https://api.grants.gov/v1/api/';
const now=()=>new Date().toISOString();
const id=()=>randomUUID();
const slug=(x)=>String(x??'').trim().slice(0,600);
export function normalizedDate(value){const v=String(value||'').trim();let match=v.match(/^(\d{2})\/(\d{2})\/(\d{4})$/);let d=match?`${match[3]}-${match[1]}-${match[2]}`:v.match(/^\d{4}-\d{2}-\d{2}(?:$|[-T ])/)?v.slice(0,10):null;if(!d)return null;const date=new Date(d+'T00:00:00Z');return !Number.isNaN(+date)&&date.toISOString().slice(0,10)===d?d:null;}
const amountOf=(value)=>{if(value===null||value===undefined||String(value).trim()==='')return null;const s=String(value).replace(/,/g,'').trim();return /^\d+(?:\.\d{1,2})?$/.test(s)&&Number.isFinite(+s)&&+s<=1e12?+s:null;};
const labels=(arr)=>Array.isArray(arr)?arr.map(x=>slug(x?.description)).filter(Boolean).join('; '):'';
// No arbitrary URL, attachment retrieval, API key, or private organization data is sent.
export async function grantsGovRequest(path,payload,{fetcher=fetch}={}){
  if(!['search2','fetchOpportunity'].includes(path))throw new Error('Unknown grant endpoint');
  const response=await fetcher(BASE+path,{method:'POST',headers:{'Content-Type':'application/json','Accept':'application/json'},body:JSON.stringify(payload),signal:AbortSignal.timeout(8000),redirect:'error'});
  if(!response.ok)throw new Error(`Grants.gov HTTP ${response.status}`);
  const content=response.headers?.get('content-length');if(content&&Number(content)>5*1024*1024)throw new Error('Source response exceeds maximum size');
  const reader=response.body.getReader();let chunks=[],size=0;try{while(true){const {done,value}=await reader.read();if(done)break;size+=value.byteLength;if(size>5*1024*1024)throw new Error('Source response exceeds maximum size');chunks.push(Buffer.from(value));}}finally{await reader.cancel().catch(()=>{});}
  const parsed=JSON.parse(Buffer.concat(chunks).toString('utf8'));if(Number(parsed.errorcode)!==0||!parsed.data)throw new Error('Grants.gov returned an invalid data response');return parsed.data;
}
export function normalizeOpportunity(hit,detail){
  const ext=String(hit?.id??'');if(!/^\d{1,15}$/.test(ext)||!slug(hit.title))throw new Error('Invalid source record');
  if(detail&&String(detail.id)!==ext)throw new Error('Source detail ID mismatch');
  const s=detail?.synopsis||null;const sourceStatus=String(hit.oppStatus||'').toLowerCase();if(!['posted','forecasted','closed','archived'].includes(sourceStatus))throw new Error('Unknown source status');
  const map={posted:'Posted',forecasted:'Forecasted',closed:'Closed',archived:'Closed'};
  // Treat rich descriptions as plain text. Do not render any markup from source data.
  const description=s?.synopsisDesc?String(s.synopsisDesc).replace(/<[^>]*>/g,' ').replace(/[\u0000-\u001f]+/g,' ').trim().slice(0,10000):'';
  return {id:'gg-'+ext,external_id:ext,opportunity_number:slug(hit.number||detail?.opportunityNumber),title:slug(detail?.opportunityTitle||hit.title),funder:slug(s?.agencyName||hit.agencyName||hit.agencyCode)||'Unknown agency',sector:labels(s?.fundingActivityCategories)||'Unclassified',geography:'Not confirmed',amount:amountOf(s?.awardCeiling),currency:'USD',deadline:normalizedDate(hit.closeDate),applicant_type:labels(s?.applicantTypes)||'',description:description||'Full guidance not available in the indexed synopsis. Review the official opportunity.',source_kind:'grants.gov',source_url:`https://www.grants.gov/search-results-detail/${ext}`,status:map[sourceStatus],detail_status:s?'Retrieved':'Not retrieved'};
}
export async function discoverGrants({keyword='',request=grantsGovRequest,maxRows=12,maxDetails=8}={}){
  const result=await request('search2',{rows:maxRows,keyword,oppStatuses:'posted|forecasted',startRecordNum:0});
  if(!Array.isArray(result.oppHits))throw new Error('Source search response missing opportunity list');
  let records=[],failures=0;for(const [i,hit] of result.oppHits.slice(0,maxRows).entries()){
    let detail=null;if(i<maxDetails){try{detail=await request('fetchOpportunity',{opportunityId:Number(hit.id)});}catch{failures++;}}
    try{records.push(normalizeOpportunity(hit,detail));}catch{failures++;}
  }return {records,failures,total:Number.isInteger(result.hitCount)?result.hitCount:null};
}
export function migrateOpportunitySchema(db){
  const columns=db.prepare('PRAGMA table_info(opportunities)').all();if(columns.some(c=>c.name==='external_id'))return;
  db.exec('PRAGMA foreign_keys=OFF');try{db.exec(`BEGIN IMMEDIATE;
    CREATE TABLE opportunities_phase1 (id TEXT PRIMARY KEY,title TEXT NOT NULL,funder TEXT NOT NULL,sector TEXT NOT NULL,geography TEXT NOT NULL,amount NUMERIC CHECK(amount IS NULL OR amount >= 0),currency TEXT NOT NULL,deadline TEXT,applicant_type TEXT NOT NULL,description TEXT NOT NULL,source_kind TEXT NOT NULL CHECK(source_kind IN ('synthetic','grants.gov')),source_url TEXT,status TEXT NOT NULL,external_id TEXT UNIQUE,opportunity_number TEXT,detail_status TEXT,retrieved_at TEXT,last_checked_at TEXT);
    INSERT INTO opportunities_phase1(id,title,funder,sector,geography,amount,currency,deadline,applicant_type,description,source_kind,source_url,status) SELECT id,title,funder,sector,geography,amount,currency,deadline,applicant_type,description,source_kind,source_url,status FROM opportunities;
    DROP TABLE opportunities; ALTER TABLE opportunities_phase1 RENAME TO opportunities;`);
    const bad=db.prepare('PRAGMA foreign_key_check').all();if(bad.length)throw new Error('Migration foreign key validation failed');db.exec('COMMIT');
  }catch(e){db.exec('ROLLBACK');throw e;}finally{db.exec('PRAGMA foreign_keys=ON');}
}
export function createFundingModule({one,all,run,tx,membership,audit,request}){
  let running=false;
  function sourceStatus(uid,tid){membership(uid,tid);return sourceState();}
  function sourceState(){const last=one("SELECT * FROM source_runs WHERE source='grants.gov' ORDER BY started_at DESC LIMIT 1"),success=one("SELECT completed_at FROM source_runs WHERE source='grants.gov' AND outcome IN ('succeeded','partial') ORDER BY completed_at DESC LIMIT 1");return {source:'Grants.gov',liveCount:one("SELECT count(*) AS n FROM opportunities WHERE source_kind='grants.gov'").n,syntheticCount:one("SELECT count(*) AS n FROM opportunities WHERE source_kind='synthetic'").n,lastRun:last||null,lastSuccessful:success?.completed_at||null,stale:!success||Date.now()-Date.parse(success.completed_at)>48*3600000,connector:'Public official API; connection depends on network access',sourceDocs:'https://grants.gov/api/api-guide'};}
  function emitAlert(tid,oid,kind,message,dedupeKey){run('INSERT OR IGNORE INTO funding_alerts(id,tenant_id,opportunity_id,kind,message,created_at,dedupe_key) VALUES(?,?,?,?,?,?,?)',id(),tid,oid,kind,message,now(),dedupeKey);}
  async function syncSource(uid,tid,body={}){membership(uid,tid,'grants.write');const keyword=String(body.keyword??'').trim();if(keyword.length>80||/[\x00-\x1f]/.test(keyword))throw new HttpError(422,'INVALID_QUERY','Use a short public keyword (80 characters or fewer).');if(body.publicQueryConfirmed!==true)throw new HttpError(422,'CONSENT_REQUIRED','Confirm you are sending a public search keyword, not private information.');if(running)throw new HttpError(409,'SYNC_IN_PROGRESS','A source refresh is already running.');const recent=one("SELECT started_at FROM source_runs WHERE source='grants.gov' ORDER BY started_at DESC LIMIT 1");if(recent&&Date.now()-Date.parse(recent.started_at)<30000)throw new HttpError(429,'SYNC_COOLDOWN','Wait 30 seconds between source refresh attempts.');
    running=true;const rid=id();run("INSERT INTO source_runs(id,source,started_at,outcome) VALUES(?, 'grants.gov', ?, 'running')",rid,now());try{
      const result=await discoverGrants({keyword,request});let inserted=0;
      tx(()=>{for(const o of result.records){const previous=one('SELECT * FROM opportunities WHERE id=?',o.id);const stamp=now();
        // Detail failure may update a check timestamp but must not erase previous detail/version.
        if(previous?.detail_status==='Retrieved'&&o.detail_status!=='Retrieved'){
          // Retain previously retrieved detail fields, while refreshing search result status and closing date.
          for(const field of ['sector','amount','applicant_type','description','detail_status'])o[field]=previous[field];
        }
        const snapshot=JSON.stringify(o),digest=createHash('sha256').update(snapshot).digest('hex');
        const changed=!one('SELECT 1 FROM opportunity_versions WHERE opportunity_id=? AND version_hash=?',o.id,digest);
        run(`INSERT INTO opportunities(id,title,funder,sector,geography,amount,currency,deadline,applicant_type,description,source_kind,source_url,status,external_id,opportunity_number,detail_status,retrieved_at,last_checked_at) VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)
          ON CONFLICT(id) DO UPDATE SET title=excluded.title,funder=excluded.funder,sector=excluded.sector,geography=excluded.geography,amount=excluded.amount,currency=excluded.currency,deadline=excluded.deadline,applicant_type=excluded.applicant_type,description=excluded.description,source_url=excluded.source_url,status=excluded.status,opportunity_number=excluded.opportunity_number,detail_status=excluded.detail_status,retrieved_at=CASE WHEN ?=1 THEN excluded.retrieved_at ELSE opportunities.retrieved_at END,last_checked_at=excluded.last_checked_at`,o.id,o.title,o.funder,o.sector,o.geography,o.amount,o.currency,o.deadline,o.applicant_type,o.description,o.source_kind,o.source_url,o.status,o.external_id,o.opportunity_number,o.detail_status,stamp,stamp,changed?1:0);
        if(!previous)inserted++;
        if(changed){run('INSERT OR IGNORE INTO opportunity_versions VALUES(?,?,?,?,?,?)',id(),o.id,digest,stamp,o.source_url,snapshot);
          if(previous){const watchers=all('SELECT tenant_id FROM opportunity_watches WHERE opportunity_id=? UNION SELECT tenant_id FROM grants WHERE opportunity_id=?',o.id,o.id);for(const w of watchers)emitAlert(w.tenant_id,o.id,'Source change',`${o.title}: source record changed. Review official details and any affected application.`,`change:${o.id}:${digest}`);}}
      }
      run('UPDATE source_runs SET completed_at=?,outcome=?,checked=?,inserted=?,error=? WHERE id=?',now(),result.failures?'partial':'succeeded',result.records.length,inserted,result.failures?`${result.failures} record/detail request(s) could not be validated.`:null,rid);audit(uid,tid,'source.refresh.completed',rid,{checked:result.records.length,inserted});});
      return sourceState();
    }catch(e){run("UPDATE source_runs SET completed_at=?,outcome='failed',error=? WHERE id=?",now(),'Source unavailable or invalid response. Last successful records retained.',rid);audit(uid,tid,'source.refresh.failed',rid);return sourceState();}finally{running=false;}
  }
  function setWatch(uid,tid,oid,enabled){membership(uid,tid,'grants.write');if(!one('SELECT id FROM opportunities WHERE id=?',oid))throw new HttpError(404,'NOT_FOUND','Opportunity not found.');if(typeof enabled!=='boolean')throw new HttpError(422,'INVALID_WATCH','Watch setting must be true or false.');return tx(()=>{if(enabled)run('INSERT OR IGNORE INTO opportunity_watches VALUES(?,?,?,?)',tid,oid,uid,now());else run('DELETE FROM opportunity_watches WHERE tenant_id=? AND opportunity_id=?',tid,oid);audit(uid,tid,enabled?'opportunity.watched':'opportunity.unwatched',oid);return {watched:enabled};});}
  function alerts(uid,tid){membership(uid,tid);const rows=all('SELECT DISTINCT o.id,o.title,o.deadline FROM opportunities o WHERE o.deadline IS NOT NULL AND (EXISTS(SELECT 1 FROM opportunity_watches w WHERE w.opportunity_id=o.id AND w.tenant_id=?) OR EXISTS(SELECT 1 FROM grants g WHERE g.opportunity_id=o.id AND g.tenant_id=?))',tid,tid);const today=new Date(new Date().toISOString().slice(0,10)+'T00:00:00Z');for(const o of rows){const days=Math.round((Date.parse(o.deadline+'T00:00:00Z')-today.getTime())/86400000);if(days>=0&&days<=14){const threshold=days<=3?3:14;emitAlert(tid,o.id,'Deadline',`${o.title} closes ${o.deadline}. Verify the deadline and timezone with the funder.`,`deadline:${o.id}:${o.deadline}:${threshold}`);}}return all('SELECT * FROM funding_alerts WHERE tenant_id=? ORDER BY created_at DESC LIMIT 100',tid);}
  function readAlert(uid,tid,aid){membership(uid,tid,'grants.write');if(!run('UPDATE funding_alerts SET read_at=? WHERE tenant_id=? AND id=?',now(),tid,aid).changes)throw new HttpError(404,'NOT_FOUND','Alert not found.');return {read:true};}
  function versions(uid,tid,oid){membership(uid,tid);return all('SELECT version_hash,retrieved_at,source_url,snapshot_json FROM opportunity_versions WHERE opportunity_id=? ORDER BY retrieved_at DESC',oid).map(v=>({...v,snapshot:JSON.parse(v.snapshot_json),snapshot_json:undefined}));}
  return {sourceStatus,sourceState,syncSource,setWatch,alerts,readAlert,versions};
}
