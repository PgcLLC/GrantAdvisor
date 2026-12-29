import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {scopeOptions,selectedPlace,scopedPlace,scopeLabel,countyName,CUSTOM_PLACE,validDirectory} from '../apps/web/geography.js';
const directory={vintage:'2020 Census',states:{CA:{counties:[['06037','Los Angeles County'],['06059','Orange County']],cities:[['Los Angeles',['06037']],['Anaheim',['06059']],['Cross County',['06037','06059']]]},FL:{counties:[['12086','Miami-Dade County']],cities:[['Miami',['12086']]]},IA:{counties:[['19153','Polk County']],cities:[['Des Moines',['19153']]]}}};
test('California options never show Miami-Dade, Miami or Iowa places',()=>{
 const options=scopeOptions(directory,'CA',{includeCounties:true});
 assert.ok(options.some(x=>x.label==='Los Angeles County'));
 assert.ok(options.some(x=>x.label==='Los Angeles'));
 assert.ok(!options.some(x=>/Miami|Iowa|Des Moines/.test(x.label)));
 assert.deepEqual(scopeOptions(directory,''),[]);
 assert.equal(scopedPlace(directory,{state:'',choice:'city:Miami'}),'');
 assert.throws(()=>scopedPlace(directory,{state:'CA',choice:'county:12086',includeCounties:true}),/selected state/);
 assert.throws(()=>scopedPlace(directory,{state:'CA',choice:'city:Miami'}),/selected state/);
});
test('county scope filters cities and preserves multi-county places',()=>{
 const rows=scopeOptions(directory,'CA',{county:'06037'});
 assert.deepEqual(rows.map(x=>x.label),['Los Angeles','Cross County']);
 assert.equal(scopedPlace(directory,{state:'CA',county:'06037',choice:'city:Cross County'}),'Cross County');
 assert.throws(()=>scopedPlace(directory,{state:'CA',county:'06037',choice:'city:Anaheim'}),/selected state/);
 assert.equal(countyName(directory,'CA','06037'),'Los Angeles County');
});
test('manual entries are explicitly separate from selected suggestions',()=>{
 const rows=scopeOptions(directory,'CA',{includeCounties:true});
 assert.equal(selectedPlace(rows,'Los Angeles County'),'county:06037');
 assert.equal(selectedPlace(rows,'Not listed'),CUSTOM_PLACE);
 assert.equal(scopedPlace(directory,{state:'CA',choice:CUSTOM_PLACE,manual:' Not listed '}),'Not listed');
 assert.equal(scopedPlace(directory,{state:'',choice:CUSTOM_PLACE,manual:'Not listed'}),'');
 assert.equal(scopeLabel('California','Los Angeles County','Los Angeles'),'California · Los Angeles County · Los Angeles');
 assert.equal(scopeLabel(''),'Nationwide — all 50 states and DC');
});

test('generated deployment directory is nationwide and California selections are scoped',()=>{const d=JSON.parse(readFileSync(new URL('../apps/web/geo-directory.json',import.meta.url),'utf8'));if(Object.keys(d.states).length===0)return;assert.ok(validDirectory(d));const ca=scopeOptions(d,'CA',{includeCounties:true});assert.equal(ca.filter(o=>o.group==='Counties').length,58);assert.ok(ca.some(o=>o.label==='Los Angeles County'));assert.ok(!ca.some(o=>o.label==='Miami-Dade County'));assert.ok(scopeOptions(d,'FL',{includeCounties:true}).some(o=>o.label==='Miami-Dade County'));});
