// Public Census reference. These choices identify places, not verified funder eligibility.
export const CUSTOM_PLACE='manual';
export function scopeOptions(directory,state,{county='',includeCounties=false}={}){
  if(!state||!directory?.states?.[state])return [];
  const ref=directory.states[state];
  const counties=includeCounties?ref.counties.map(([fips,name])=>({value:'county:'+fips,label:name,place:name,group:'Counties'})):[];
  const cities=ref.cities.filter(([,fips])=>!county||fips.includes(county)).map(([name])=>({value:'city:'+name,label:name,place:name,group:'Cities and Census places'}));
  return [...counties,...cities];
}
export function selectedPlace(options,value){
  if(!value)return '';
  return options.find(o=>o.place.toLowerCase()===String(value).trim().toLowerCase())?.value||CUSTOM_PLACE;
}
export function scopedPlace(directory,{state,county='',choice='',manual='',includeCounties=false}){
  if(!state||!choice)return '';
  if(choice===CUSTOM_PLACE)return String(manual||'').trim();
  const option=scopeOptions(directory,state,{county,includeCounties}).find(o=>o.value===choice);
  if(!option)throw Error('Choose a city or county in the selected state.');
  return option.place;
}
export function scopeLabel(stateName,countyName='',place=''){
  if(!stateName)return 'Nationwide — all 50 states and DC';
  return [stateName,countyName,place&&place!==countyName?place:''].filter(Boolean).join(' · ');
}
export function countyName(directory,state,fips){
  return directory?.states?.[state]?.counties.find(c=>c[0]===fips)?.[1]||'';
}
export function validDirectory(d){
  return d?.vintage==='2020 Census'&&d.states&&Object.keys(d.states).length===51&&Object.values(d.states).every(x=>Array.isArray(x.counties)&&x.counties.length>0&&Array.isArray(x.cities)&&x.cities.length>0);
}
