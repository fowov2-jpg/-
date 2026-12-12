import {VEHICLE_MODELS} from './content.js';
import {classicVehicleArt} from './fleet-art.js';
export const STAFF=[
 [{name:'Алексей Волков',role:'Старший сантехник',initials:'АВ',years:12},{name:'Сергей Морозов',role:'Сантехник',initials:'СМ',years:6}],
 [{name:'Дмитрий Соколов',role:'Старший электрик',initials:'ДС',years:10},{name:'Андрей Козлов',role:'Электромонтёр',initials:'АК',years:5}],
 [{name:'Михаил Петров',role:'Мастер участка',initials:'МП',years:14},{name:'Иван Лебедев',role:'Мастер по ремонту',initials:'ИЛ',years:7}]
];
// Original drawings; SVG viewport keeps the full vehicle visible even on narrow cards.
export function vehicle(service=0,model='van',options={}){
 const art=classicVehicleArt(model)??classicVehicleArt('van'),color=['#f25b58','#f7c74d','#52b6fb'][service]??'#52b6fb';
 const name=VEHICLE_MODELS.find(v=>v.id===model)?.name??VEHICLE_MODELS[0].name;
 const [x,y,w,h]=art.rect,[iw,ih]=art.size;
 return `<div class="vehiclePhoto topdown" role="img" aria-label="${name}" data-model="${model}" data-art="classic-${art.kind}"${options.overhead?' data-view="overhead"':''} style="aspect-ratio:${w}/${h};background-image:none"><svg aria-hidden="true" viewBox="${x} ${y} ${w} ${h}" preserveAspectRatio="xMidYMid meet" style="display:block;width:100%;height:100%;overflow:hidden"><svg x="${x}" y="${y}" width="${w}" height="${h}" viewBox="${x} ${y} ${w} ${h}" overflow="hidden"><image href="${art.src}" width="${iw}" height="${ih}"/></svg></svg>${options.overhead?'':`<span class="fleetService" style="--fleet-color:${color}"></span>`}</div>`;
}
