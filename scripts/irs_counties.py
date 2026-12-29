"""Load immutable 2020 Census county/place code lists into the staging county reference."""
import argparse
import csv
import hashlib
import hmac
import io
import json
import os
import re
import time
import urllib.request
import urllib.error
from scripts.irs_discovery import STATES, open_url

BASE='https://www2.census.gov/geo/docs/reference/codes2020/'
COUNTIES=BASE+'national_county2020.txt'
PLACES=BASE+'national_place_by_county2020.txt'
RPC='https://eslnhqlukedkrxcajowo.supabase.co/rest/v1/rpc/gl_irs_county_worker'
MAX_BYTES=5_000_000

def read_source(url):
    if url not in (COUNTIES,PLACES): raise ValueError('Unapproved reference source')
    with open_url(url,timeout=90) as r: raw=r.read(MAX_BYTES+1)
    if len(raw)>MAX_BYTES: raise ValueError('Reference source too large')
    return raw

def city_name(name):
    # Strip legal-statistical suffix once; Kansas City city -> Kansas City.
    name=' '.join(name.split())
    name=re.sub(r' \(balance\)$','',name,flags=re.I)
    name=re.sub(r' (city and borough|city and county|consolidated government|metropolitan government|unified government|municipality|borough|village|town|city|CDP|comunidad|zona urbana)$','',name,flags=re.I)
    return name

def rows(raw,required):
    try: text=raw.decode('utf-8-sig')
    except UnicodeDecodeError: text=raw.decode('cp1252')
    reader=csv.DictReader(io.StringIO(text),delimiter='|')
    if not set(required).issubset(reader.fieldnames or ()): raise ValueError('Unexpected Census headers')
    return reader

def parse_reference(county_raw,place_raw):
    counties={}; places={}
    for r in rows(county_raw,('STATE','STATEFP','COUNTYFP','COUNTYNAME')):
        state=r['STATE']; fips=r['STATEFP']+r['COUNTYFP']
        if state not in STATES: continue
        name=' '.join(r['COUNTYNAME'].split())
        if not re.fullmatch(r'\d{5}',fips) or not 1<=len(name)<=120: raise ValueError('Invalid county source row')
        row=dict(fips=fips,state=state,name=name)
        if fips in counties and counties[fips]!=row: raise ValueError('Conflicting county code')
        counties[fips]=row
    for r in rows(place_raw,('STATE','STATEFP','COUNTYFP','PLACEFP','PLACENAME')):
        state=r['STATE']; fips=r['STATEFP']+r['COUNTYFP']; place_id=r['PLACEFP']
        if state not in STATES: continue
        city=city_name(r['PLACENAME'])
        if fips not in counties or counties[fips]['state']!=state or not re.fullmatch(r'\d{5}',place_id) or not 1<=len(city)<=120: raise ValueError('Invalid place/county source row')
        row=dict(state=state,fips=fips,place_id=place_id,city=city)
        k=(state,fips,place_id)
        if k in places and places[k]!=row: raise ValueError('Conflicting place/county code')
        places[k]=row
    return sorted(counties.values(),key=lambda x:x['fips']),sorted(places.values(),key=lambda x:(x['state'],x['fips'],x['place_id']))

def signed_rpc(action,**fields):
    key=os.environ.get('GL_IRS_INGEST_KEY',''); publishable=os.environ.get('GL_IRS_PUBLISHABLE_KEY','')
    if not re.fullmatch(r'[0-9a-f]{64}',key) or not re.fullmatch(r'sb_publishable_[A-Za-z0-9_-]+',publishable): raise RuntimeError('Staging reference credentials unavailable')
    payload=json.dumps(dict(action=action,issued=int(time.time()),**fields),separators=(',',':'),ensure_ascii=True)
    mac=hmac.new(bytes.fromhex(key),payload.encode(),hashlib.sha256).hexdigest()
    try:
        with open_url(RPC,json.dumps(dict(p_payload=payload,p_mac=mac)).encode(),{'apikey':publishable,'Content-Type':'application/json'},timeout=60) as r:
            raw=r.read(1_000_001)
        if len(raw)>1_000_000: raise RuntimeError('Reference RPC response too large')
        return json.loads(raw)
    except urllib.error.HTTPError as e: raise RuntimeError('County reference RPC HTTP '+str(e.code)) from None

def run(verify_only=False):
    county_raw=read_source(COUNTIES); place_raw=read_source(PLACES)
    counties,places=parse_reference(county_raw,place_raw)
    if not 3000<=len(counties)<=3300 or not 30000<=len(places)<=40000 or {x['state'] for x in counties}!=STATES or {x['state'] for x in places}!=STATES: raise RuntimeError('Incomplete national Census reference')
    meta=dict(county_hash=hashlib.sha256(county_raw).hexdigest(),place_hash=hashlib.sha256(place_raw).hexdigest())
    print('Census 2020 source verified: counties=%d place_county_rows=%d jurisdictions=%d' % (len(counties),len(places),len(STATES)))
    if verify_only: return
    result=signed_rpc('begin',**meta,counties=len(counties),places=len(places))
    if result.get('status')=='ok': print('County reference already loaded:',json.dumps(result));return
    for action,entries in [('counties',counties),('places',places)]:
        for i in range(0,len(entries),500): signed_rpc(action,**meta,rows=entries[i:i+500])
    result=signed_rpc('finalize',**meta)
    if result.get('status')!='ok' or result.get('counties')!=len(counties) or result.get('places')!=len(places): raise RuntimeError('County reference not ready')
    print('County reference ready:',json.dumps(result))

if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('--verify-only',action='store_true');a=p.parse_args()
    try: run(a.verify_only)
    except (ValueError,RuntimeError,OSError) as e:
        # Never log secret keys, HTTP bodies, or signed request payloads.
        raise SystemExit('County loader failed: '+(str(e) if isinstance(e,(RuntimeError,ValueError)) else 'source unavailable')) from None
