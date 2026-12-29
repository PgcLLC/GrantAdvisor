"""Export a compact public-reference UI directory, not tenant or IRS award data."""
import json
from pathlib import Path
from scripts.irs_counties import COUNTIES,PLACES,read_source,parse_reference
from scripts.irs_discovery import STATES

def build_directory(counties,places):
    states={s:{'counties':[],'cities':[]} for s in sorted(STATES)}
    cities={s:{} for s in STATES}
    for row in counties:
        states[row['state']]['counties'].append([row['fips'],row['name']])
    for row in places:
        name=row['city']
        # Preserve source spelling, collate duplicate normalized names and keep every candidate county.
        key=name.casefold()
        entry=cities[row['state']].setdefault(key,[name,set()])
        entry[1].add(row['fips'])
    for state in states:
        states[state]['counties'].sort(key=lambda c:(c[1].casefold(),c[0]))
        states[state]['cities']=[[name,sorted(fips)] for name,fips in sorted(cities[state].values(),key=lambda c:c[0].casefold())]
    return {'vintage':'2020 Census','states':states}

def main():
    counties,places=parse_reference(read_source(COUNTIES),read_source(PLACES))
    if not 3000<=len(counties)<=3300 or not 30000<=len(places)<=40000 or {r['state'] for r in counties}!=STATES or {r['state'] for r in places}!=STATES:
        raise SystemExit('Public geography source is incomplete')
    data=json.dumps(build_directory(counties,places),ensure_ascii=False,separators=(',',':')).encode()
    if len(data)>1_200_000: raise SystemExit('Public geography asset exceeds deployment budget')
    Path('apps/web/geo-directory.json').write_bytes(data)
    print('Generated UI reference:',len(counties),'county equivalents,',len(places),'place-county relationships,',len(data),'bytes.')

if __name__=='__main__':main()
