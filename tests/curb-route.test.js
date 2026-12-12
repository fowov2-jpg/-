import {test} from 'node:test';
import assert from 'node:assert/strict';
import {district,roadStop,pathLength,TW,TH,ROAD_X,ROAD_Y} from '../web/campaign-city.js';
import {nativeStreetRoute as streetRoute} from '../tools/native-road-graph.mjs';
import {freshTerritoryCompany} from '../web/campaign-engine.js';
import {parking} from '../web/territory-progression.js';
const onAxis=(v,step,axes)=>axes.some(a=>Math.abs(((v%step)+step)%step-a)<.001);
const onRoad=p=>onAxis(p[0],TW,ROAD_X)||onAxis(p[1],TH,ROAD_Y);
test('A real curb bay uses its own street before turning towards every initial contract',()=>{
 for(const seed of [0,1,112,2026]){
  const state=freshTerritoryCompany(seed);
  for(const cr of state.crews){
   const bay=parking(state,cr.id);
   assert.deepEqual(bay,cr.point);
   for(const h of state.operations.houses){
    const dest=roadStop(district(seed,0).homes[h.id]);
    for(const [a,b] of [[bay,dest],[dest,bay]]){
     const path=streetRoute(a,b);
     assert.deepEqual(path[0],a);assert.deepEqual(path.at(-1),b);
     assert.ok(pathLength(path)>0);
     for(let i=1;i<path.length;i++){
      const p=path[i-1],q=path[i],len=Math.hypot(q[0]-p[0],q[1]-p[1]);
      assert.ok(p[0]===q[0]||p[1]===q[1],'Non-orthogonal street segment');
      if(len<=22 && (i===1||i===path.length-1))continue;
      assert.ok(onRoad(p)&&onRoad(q)&&onRoad([(p[0]+q[0])/2,(p[1]+q[1])/2]),'Vehicle left road graph: '+JSON.stringify(path));
      assert.ok(p[0]===q[0]?onAxis(p[0],TW,ROAD_X):onAxis(p[1],TH,ROAD_Y),'Route cuts through a city block');
     }
    }
   }
  }
 }
});
