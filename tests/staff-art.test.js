import {test} from 'node:test';
import assert from 'node:assert/strict';
import {staffIdentity,staffPortrait} from '../web/staff-art.js';
import {PEOPLE} from '../web/content.js';
import {employeeDailyCost} from '../web/campaign-balance.js';
import * as E from '../web/campaign-engine.js';
test('Original roster portraits are distinct, deterministic and independent of level/fatigue',()=>{
 const roster=PEOPLE.map((r,id)=>({id,name:r[0],service:r[1],level:r[2],fatigue:0}));
 assert.equal(new Set(roster.map(staffPortrait)).size,18);
 for(const p of roster){assert.equal(staffPortrait(p),staffPortrait({...p,level:5,fatigue:99}));assert.ok(staffIdentity(p).years>0);}
 assert.equal(staffIdentity({id:42,name:'Новый сотрудник',service:2}).years,null);
});
test('Staff portrait introduces no save fields and real shift cost is unchanged',()=>{
 const s=E.freshTerritoryCompany(112),raw=E.encode(s);
 for(const p of s.employees){staffPortrait(p);assert.equal(employeeDailyCost(p),1000+p.level*300);}
 assert.equal(E.encode(s),raw);
 assert.deepEqual(E.decode(raw).employees,s.employees);
});
