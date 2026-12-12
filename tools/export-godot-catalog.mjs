// Build-time only: reuse the existing campaign, not a second invented city.
import {mkdirSync,writeFileSync} from 'node:fs';
import {freshTerritoryCompany,start,tick,dispatch,expenses} from '../web/campaign-engine.js';
import * as E from '../web/campaign-engine.js';
import {ART,district,roadStop,pathLength,SOURCE,TW,TH,DW,DH} from '../web/campaign-city.js';
import {nativeStreetRoute as streetRoute} from './native-road-graph.mjs';
import {bridgeSites} from '../web/city-geography.js';
import {FLEET_ART,classicVehicleArt} from '../web/fleet-art.js';
import {VEHICLE_MODELS,PEOPLE,ROLES} from '../web/content.js';
import {SCENARIOS,WEATHER,EQUIPMENT} from '../web/operations-content.js';
import {fuelFor,PART_PRICES,repairTime} from '../web/campaign-balance.js';
import * as T from '../web/territory-progression.js';
import * as C from '../web/career-progression.js';
import assert from 'node:assert/strict';
const s=freshTerritoryCompany(112),city=district(s.seed,0),initial=structuredClone(s);
const houses=E.Operations.currentHouses(s);
const plan=C.schedule(s).map((p,id)=>{
 const def=SCENARIOS[p.kind],home=houses[p.home%houses.length],cr=s.crews.find(c=>c.service===def.service),v=s.vehicles.find(v=>v.id===cr.vehicle),model=VEHICLE_MODELS.find(m=>m.id===v.model);
 const destination=roadStop(city.homes[home.id]),out=streetRoute(cr.point,destination),back=streetRoute(destination,T.parking(s,cr.id));
 assert.equal(def.work.length,1);const work=def.work[0],weather=WEATHER[0];
 function base(path){return Math.max(3,Math.ceil(pathLength(path)/(180*model.speed)*weather.travel));}
 function rush(path){return path.some((p,i)=>i&&Math.min(p[0],path[i-1][0])<2124&&Math.max(p[0],path[i-1][0])>=2124)?4:2;}
 return {id,minute:p.minute,kind:p.kind,home:home.id,address:city.homes[home.id].name,point:[city.homes[home.id].x,city.homes[home.id].y],title:def.title,brief:def.brief,service:def.service,priority:def.priority,deadline:def.deadline,reward:def.reward,quantity:work.quantity,work_minutes:repairTime(s,work,cr),work_label:work.label,damage_rate:def.rate*(1+(70-home[def.system])/100),system:def.system,condition:home[def.system],out,back,travel:base(out),return_minutes:base(back),rush: rush(out),return_rush:rush(back),fuel:fuelFor(out)+fuelFor(back)};
});
const reference=freshTerritoryCompany(112);start(reference);
for(let i=0;i<480;i++){
 for(const call of [...reference.calls])for(const crew of reference.crews)if(!E.Operations.reason(reference,call,crew))dispatch(reference,call.mission,crew.id);
 tick(reference,1);
}
assert.equal(reference.report.results.length,3);assert.ok(reference.report.results.every(r=>r.success&&!r.late));
const models=VEHICLE_MODELS.map(m=>({...m,art:classicVehicleArt(m.id),length:FLEET_ART[m.id]?.length??54}));
const areas=T.AREA_NAMES.map((name,id)=>({id,name,groups:T.districts(112,id).map(d=>({id:d.id,name:d.name,capacity:d.capacity,ids:d.ids,x:d.x,y:d.y}))}));
assert.equal(areas.length,20);for(const a of areas)assert.equal(a.groups.reduce((n,g)=>n+g.capacity,0),999);
const data={schema:1,source:'7a7520d4cbe69797f9d2437925dda9c1a79c37b7',seed:112,initial,art:ART,source_rect:SOURCE,tile_width:TW,tile_height:TH,width:DW,height:DH,layouts:city.layouts,bridges:bridgeSites(112,city.origin),homes:city.homes,areas,models,people:PEOPLE,roles:ROLES,scenarios:SCENARIOS,equipment:EQUIPMENT,weather:WEATHER[0],plan,contracts:houses.reduce((n,h)=>n+h.rate,0),expenses:expenses(s),reliable_reward:{cash:T.OBJECTIVES.find(o=>o.id==='reliable').cash,points:T.OBJECTIVES.find(o=>o.id==='reliable').points},reference:{money:reference.money,stock:reference.stock,vehicles:reference.vehicles,results:reference.report.results,trust:reference.report.trust,points:reference.operations.career.earned}};
for (const area of areas) {
 const sample=freshTerritoryCompany(112);sample.region=area.id;
 area.patterns=Array.from({length:3},(_,day)=>{sample.day=day;return T.scheduleKinds(sample);});
}
data.secondShift=C.schedule({...initial,day:2}).map(row=>row.kind);
data.objectives=T.OBJECTIVES; data.weathers=WEATHER;
// Godot renders one local viewport. Translate the web world's global coordinates
// once at build time so addresses, river crossings and road stops agree.
mkdirSync('godot/data',{recursive:true});
for(const area of areas){
 const local=district(112,area.id),[ox,oy]=local.origin;
 const homes=local.homes.map(h=>({...h,x:h.x-ox,y:h.y-oy}));
 const layouts=local.layouts.map(l=>({...l,col:l.col-ox/TW,row:l.row-oy/TH}));
 const bridges=bridgeSites(112,local.origin).map(b=>({...b,x:b.x-ox,y:b.y-oy}));
 area.origin=local.origin;
 for(const g of area.groups){g.x-=ox;g.y-=oy;}
 const routes=homes.map(home=>initial.crews.map(cr=>{
 const dest=roadStop(home),out=streetRoute(cr.point,dest),back=streetRoute(dest,cr.point);
 return {out,back,travel:Math.max(3,Math.ceil(pathLength(out)/180)),return_minutes:Math.max(3,Math.ceil(pathLength(back)/180)),fuel:fuelFor(out)+fuelFor(back)};
}));

 if(!area.id)data.routes=routes;
 else writeFileSync('godot/data/region-'+area.id+'.json',JSON.stringify({homes,layouts,bridges,routes}));
}
mkdirSync('godot/data',{recursive:true});writeFileSync('godot/data/first_shift.json',JSON.stringify(data));console.log('Native catalog:',areas.length,'areas,',models.length,'vehicles,',plan.length,'first-shift incidents; JS baseline',JSON.stringify(data.reference));
const sample=freshTerritoryCompany(112);
start(sample);
dispatch(sample,0,1);
tick(sample,4);
writeFileSync('godot/tests/web-v9.json',E.encode(sample));
