// Native build-time route graph. Keep the v9 WebView save contract intact.
import {roadStop,TW,TH,ROAD_X,ROAD_Y} from '../web/campaign-city.js';
function axes(value,step,offsets){const tile=Math.floor(value/step);return offsets.flatMap(o=>[-1,0,1].map(t=>(tile+t)*step+o));}
function onVertical(p){return ROAD_X.some(x=>Math.abs(((p[0]%TW)+TW)%TW-x)<.001);}
function nearestAxis(v,step,os){return axes(v,step,os).reduce((a,b)=>Math.abs(a-v)<Math.abs(b-v)?a:b);}
// The curb bay is offset 14 world units from its road axis. Snap endpoints
// onto the existing road graph before selecting junctions, then retain the
// short curb connectors. The old orientation test treated the bay as a
// horizontal road and could route a van through an entire residential block.
export function nativeStreetRoute(a,b){
 if(a[0]===b[0]&&a[1]===b[1])return [[...a]];
 const start=roadStop({x:a[0],y:a[1]}),end=roadStop({x:b[0],y:b[1]});
 let path;
 if(onVertical(start)&&onVertical(end)){const y=nearestAxis((start[1]+end[1])/2,TH,ROAD_Y);path=[start,[start[0],y],[end[0],y],end];}
 else if(!onVertical(start)&&!onVertical(end)){const x=nearestAxis((start[0]+end[0])/2,TW,ROAD_X);path=[start,[x,start[1]],[x,end[1]],end];}
 else if(onVertical(start))path=[start,[start[0],end[1]],end];else path=[start,[end[0],start[1]],end];
 // A single shared axis must not detour via an unnecessary intersection.
 if(start[0]===end[0]&&onVertical(start)||start[1]===end[1]&&!onVertical(start)&&!onVertical(end))path=[start,end];
 path=[a,...path,b];
 return path.filter((p,i)=>!i||p.some((v,j)=>v!==path[i-1][j])).map(p=>[...p]);
}
