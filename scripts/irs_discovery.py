"""Bounded IRS TEOS 990-PF archive importer. Only organization-level US paid awards.

Runs outside the application, uses official ZIP sources and a narrow staging HMAC
RPC. No raw filings, individual grants, street addresses, officers or donor data
are persisted. All checkpoint writes and rows commit together inside Postgres.
"""
import argparse
import datetime as dt
import hashlib
import hmac
import json
import os
import re
import sys
import tempfile
import time
import urllib.error
import urllib.request
import zipfile
from decimal import Decimal, InvalidOperation
from xml.etree import ElementTree as ET

SOURCE = 'https://www.irs.gov/charities-non-profits/form-990-series-downloads'
ARCHIVE_RE = re.compile(r'https://apps\.irs\.gov/pub/epostcard/990/xml/(20\d{2})/\1_TEOS_XML_\d{2}[A-Z]\.zip')
MEMBER_RE = re.compile(r'(\d{15,24})_public\.xml$', re.I)
RPC = 'https://eslnhqlukedkrxcajowo.supabase.co/rest/v1/rpc/gl_irs_worker'
STATES = set('AL AK AZ AR CA CO CT DE FL GA HI ID IL IN IA KS KY LA ME MD MA MI MN MS MO MT NE NV NH NJ NM NY NC ND OH OK OR PA RI SC SD TN TX UT VT VA WA WV WI WY DC'.split())
XML_LIMIT = 12_000_000
ZIP_LIMIT = 1_500_000_000
TOPICS = [('food security',r'food bank|food pantry|hunger|nutrition|meals|food security'),('housing',r'housing|homeless|shelter|affordable home'),('workforce',r'workforce|employment|job train|career|vocational'),('education',r'educat|school|literacy|scholarship|college|student|learning|teacher|university'),('health',r'health|hospital|medical|clinic|disease|cancer|mental health|patient|caregiving'),('environment',r'environment|conservation|wildlife|climate|nature|habitat|sustainab'),('arts',r'arts|music|theater|theatre|museum|culture|dance|orchestra'),('research',r'research|scientific|science'),('youth and families',r'youth|children|child care|family|families|parent|adolescent'),('community development',r'community development|community center|neighborhood|civic|economic development'),('general support',r'general|operating|unrestricted|charitable support')]

class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *args, **kwargs):
        return None

OPENER = urllib.request.build_opener(NoRedirect)

def open_url(url, data=None, headers=None, timeout=60):
    return OPENER.open(urllib.request.Request(url, data=data, headers={'User-Agent':'GrantLattice-IRS-Research/1.0', **(headers or {})}), timeout=timeout)

def clean(value, length=240):
    return ' '.join((value or '').split())[:length]

def value(el, path):
    return clean(el.findtext(path, default='')) if el is not None else ''

def business(el, path):
    obj = el.find(path) if el is not None else None
    return clean(' '.join(filter(None, [value(obj,'BusinessNameLine1Txt'),value(obj,'BusinessNameLine2Txt')])))

def amt(raw, *, zero=False):
    try:
        value = Decimal(raw.strip().replace(',',''))
        if not value.is_finite() or value > Decimal('1000000000000') or value < 0 or (not zero and value==0) or value.as_tuple().exponent < -2:
            return None
        return format(value,'f')
    except (InvalidOperation, AttributeError):
        return None

def topic(purpose):
    text = purpose.lower()
    return next((label for label, pattern in TOPICS if re.search(pattern,text)), 'other / unspecified')

def filing_from_xml(raw, member):
    """Return a structured record, None for non-PF or unsupported/malformed forms."""
    m=MEMBER_RE.fullmatch(member)
    if not m or len(raw)>XML_LIMIT or b'<!DOCTYPE' in raw.upper() or b'<!ENTITY' in raw.upper():
        return None
    # IRS TEOS UTF-8. Reject alternate encodings rather than bypassing entity checks.
    try:
        decoded=raw.decode('utf-8-sig')
        if '\x00' in decoded or re.search(r'encoding\s*=\s*["\'](?!utf-8["\']|us-ascii["\'])',decoded[:200],re.I):
            return None
        root=ET.fromstring(decoded)
    except (ET.ParseError, UnicodeError):
        return None
    for el in root.iter():
        if isinstance(el.tag,str): el.tag=el.tag.rsplit('}',1)[-1]
    if root.tag!='Return': return None
    header=root.find('ReturnHeader'); pf=root.find('ReturnData/IRS990PF')
    if header is None or pf is None: return None
    filer=header.find('Filer'); ein=value(filer,'EIN'); funder=business(filer,'BusinessName'); tax_end=value(header,'TaxPeriodEndDt')
    try:
        fiscal=dt.date.fromisoformat(tax_end)
        if fiscal < dt.date(1990,1,1) or fiscal>dt.date.today(): return None
    except ValueError: return None
    if not re.fullmatch(r'\d{9}',ein) or not funder: return None
    supp=pf.find('SupplementaryInformationGrp')
    paid=list(supp.findall('GrantOrContributionPdDurYrGrp')) if supp is not None else []
    # Attachments or non-standard legacy schedules are not guessed; coverage is reported.
    only=value(supp,'OnlyContriToPreselectedInd').lower()
    preselected=True if only in ('1','true','x','yes') else False if only in ('0','false','no') else None
    amended=value(header,'AmendedReturnInd').lower() in ('1','true','x','yes') or value(pf,'AmendedReturnInd').lower() in ('1','true','x','yes')
    reported=amt(value(supp,'TotalGrantOrContriPdDurYrAmt'),zero=True)
    awards=[]; excluded=0; truncated=False
    for i,award in enumerate(paid,1):
        name=business(award,'RecipientBusinessName'); addr=award.find('RecipientUSAddress'); state=value(addr,'StateAbbreviationCd').upper(); city=clean(value(addr,'CityNm'),100); amount=amt(value(award,'Amt'))
        if not name or award.find('RecipientPersonNm') is not None or addr is None or state not in STATES or not city or amount is None:
            excluded+=1; continue
        if len(awards)>=1000:
            truncated=True; excluded+=1; continue
        # Do not save raw free-text grant purpose or address, only an explainable topic.
        purpose=value(award,'GrantOrContributionPurposeTxt')
        awards.append(dict(row_number=i,recipient=name,city=city,state=state,amount=amount,topic=topic(purpose)))
    return dict(id=m.group(1),ein=ein,funder=funder,tax_end=tax_end,amended=amended,preselected=preselected,reported_paid=reported,member=member,xml_hash=hashlib.sha256(raw).hexdigest(),rows_seen=len(paid),rows_excluded=excluded,truncated=truncated,awards=awards)

def list_archives():
    with open_url(SOURCE,timeout=45) as response:
        page=response.read(3_000_001)
    if len(page)>3_000_000: raise RuntimeError('IRS archive listing too large')
    current=dt.date.today().year
    return sorted({match.group(0) for match in ARCHIVE_RE.finditer(page.decode('utf-8','replace')) if current-2<=int(match.group(1))<=current},reverse=True)

def download(url, dest):
    if not ARCHIVE_RE.fullmatch(url): raise RuntimeError('Unapproved IRS archive URL')
    seen=0; start=time.monotonic()
    with open_url(url,timeout=90) as response, open(dest,'wb') as out:
        declared=response.headers.get('Content-Length')
        if declared and int(declared)>ZIP_LIMIT: raise RuntimeError('IRS ZIP exceeds pilot size limit')
        while True:
            chunk=response.read(1024*1024)
            if not chunk: break
            seen+=len(chunk)
            if seen>ZIP_LIMIT or time.monotonic()-start>900: raise RuntimeError('IRS ZIP exceeded bounded download')
            out.write(chunk)
    return seen

def rpc(action, **kwargs):
    key=os.environ.get('GL_IRS_INGEST_KEY',''); apikey=os.environ.get('GL_IRS_PUBLISHABLE_KEY','')
    if not re.fullmatch(r'[0-9a-f]{64}',key) or not re.fullmatch(r'sb_publishable_[A-Za-z0-9_-]+',apikey): raise RuntimeError('Configure dedicated staging IRS credentials')
    payload=json.dumps(dict(action=action,issued=int(time.time()),**kwargs),separators=(',',':'),ensure_ascii=True)
    sig=hmac.new(bytes.fromhex(key),payload.encode('utf-8'),hashlib.sha256).hexdigest()
    body=json.dumps({'p_payload':payload,'p_mac':sig},separators=(',',':')).encode()
    try:
        with open_url(RPC,body,{'apikey':apikey,'Content-Type':'application/json'},timeout=35) as response:
            raw=response.read(1_000_001)
        if len(raw)>1_000_000: raise RuntimeError('Unexpected worker response')
        return json.loads(raw)
    except urllib.error.HTTPError as exc:
        # Do not log bearer keys, signed payloads or raw error bodies.
        raise RuntimeError(f'Staging ingestion RPC returned HTTP {exc.code}') from None

def run(max_filings=100, archive_name=None):
    status=rpc('state'); progress={entry['archive']:entry for entry in status['archives']}
    if status['filings']>=status['filing_cap'] or status['awards']>=status['award_cap']:
        print('Staging storage cap reached; no import attempted.'); return
    urls=list_archives()
    if archive_name: urls=[u for u in urls if u.rsplit('/',1)[-1]==archive_name]
    if not urls: raise RuntimeError('No matching official IRS archives')
    # Start with the newest published archive, then resume or backfill older archives.
    url=next((u for u in urls if not progress.get(u.rsplit('/',1)[-1],{}).get('complete')),None)
    if url is None: print('Published archive queue complete.'); return
    archive=url.rsplit('/',1)[-1]; expected=progress.get(archive,{}).get('cursor',''); cursor=expected
    remaining_f=min(max_filings,status['filing_cap']-status['filings']); remaining_a=status['award_cap']-status['awards']
    processed=0; accepted=0; award_count=0; batch=[]; batches=0; skipped=0; last_sent=expected
    def push(complete=False):
        nonlocal last_sent,batch,batches,accepted,award_count,remaining_a
        if cursor==last_sent and not complete: return
        result=rpc('batch',archive=archive,expected_cursor=last_sent,cursor=cursor,complete=complete,filings=batch)
        accepted+=result['filings_added'];award_count+=result['awards_added'];remaining_a-=result['awards_added'];last_sent=cursor;batch=[];batches+=1
    with tempfile.TemporaryDirectory(prefix='gl-irs-') as folder:
        dest=os.path.join(folder,'archive.zip'); size=download(url,dest)
        print(f'Official archive {archive}: {size:,} bytes')
        with zipfile.ZipFile(dest) as z:
            # Never extract ZIP members to disk. Reject duplicate names and unbounded members.
            members={}
            for info in z.infolist():
                name=info.filename.rsplit('/',1)[-1]
                if not MEMBER_RE.fullmatch(name): continue
                if name in members: raise RuntimeError('Duplicate IRS archive member')
                members[name]=info
            if not members: raise RuntimeError('No recognized IRS public XML members in archive')
            completed=True
            for name,info in sorted(members.items()):
                if name<=expected: continue
                if processed>=remaining_f or batches>=100 or remaining_a<=0:
                    completed=False; break
                if info.file_size>XML_LIMIT or info.flag_bits&1:
                    skipped+=1;cursor=name;continue
                with z.open(info) as entry:
                    raw=entry.read(XML_LIMIT+1)
                record=filing_from_xml(raw,name)
                if record is not None:
                    if len(record['awards'])>remaining_a:
                        completed=False;break
                    # Keep each signed RPC comfortably under DB request bounds.
                    if batch and (len(batch)>=10 or len(json.dumps(batch+[record],ensure_ascii=True))>550_000 or sum(len(f['awards']) for f in batch)+len(record['awards'])>remaining_a): push()
                    if len(record['awards'])>remaining_a: completed=False;break
                    batch.append(record);processed+=1
                cursor=name
                if len(batch)>=10: push()
            push(complete=completed)
    print(f'Imported {accepted} filings, {award_count} organizational paid award rows; skipped {skipped} oversize/encrypted members; checkpoint saved; archive_complete={completed}.')
    if accepted==0 and processed==0 and not completed: print('No new filing imported within current pilot limits.')

if __name__=='__main__':
    parser=argparse.ArgumentParser(); parser.add_argument('--max-filings',type=int,default=100,choices=range(1,251),metavar='1..250');parser.add_argument('--archive')
    args=parser.parse_args()
    try:run(args.max_filings,args.archive)
    except (RuntimeError,OSError,ValueError,zipfile.BadZipFile) as exc:
        # Never expose upstream response URLs carrying sensitive values or raw filings.
        print(f'IRS importer failed: {type(exc).__name__}: {str(exc)[:180] if isinstance(exc,RuntimeError) else "source or archive unavailable"}',file=sys.stderr);sys.exit(1)
