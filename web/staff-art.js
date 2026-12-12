import {PEOPLE,ROLES} from './content.js';
// Original vector character artwork. Appearance is derived from the roster and
// stable employee ID, never from mutable skill, fatigue, or a saved image.
const skins=['#e5b38d','#d3a17d','#e9c19f','#bd8968','#dcb08c','#c79777'];
const hairs=['#463b34','#58463c','#3b3a38','#827a6e','#50392c','#292e31'];
const hats=['#c7d9dc','#edc164','#8cc6a6'];
const trim=['#63b5d1','#e8b955','#69bd98'];
const coats=['#294b5c','#344652','#304b43'];
const hash=s=>Array.from(s).reduce((h,c)=>Math.imul(h^c.codePointAt(0),16777619)>>>0,2166136261);
export function staffIdentity(p){
 const index=PEOPLE.findIndex(r=>r[0]===p.name&&r[1]===p.service);
 const v=index>=0?index:hash(String(p.name)+'/'+p.id)%18;
 const service=[0,1,2].includes(p.service)?p.service:0;
 return {variant:v,service,role:ROLES[service],years:index>=0?PEOPLE[index][4]:null,
  skin:skins[v%6],hair:hairs[(v*5+Math.floor(v/6))%6],helmet:hats[service],trim:trim[service],coat:coats[service]};
}
export function staffPortrait(p){
 const a=staffIdentity(p),v=a.variant,faceWidth=17+(v%3)*2,chin=49+v%3,eyes=29+(v%2),nose=37+(v%3),beard=[0,4,7,9,13,16].includes(v),glasses=[2,7,10,15].includes(v);
 return `<svg class="staffPortraitArt" data-staff-portrait="${v}" viewBox="0 0 88 104" aria-hidden="true" focusable="false" xmlns="http://www.w3.org/2000/svg">
 <rect width="88" height="104" rx="10" fill="#172b3a"/><path d="M0 76 88 35V0H0Z" fill="#263e4d"/><circle cx="45" cy="38" r="32" fill="#344f5b" opacity=".7"/><path d="M5 97V87Q5 69 28 61L35 57H53L61 61Q83 69 83 87V104H5Z" fill="#11232d"/>
 <path d="M7 104V86Q9 71 31 64L36 60H52L57 64Q79 71 81 86V104Z" fill="${a.coat}"/><path d="M9 85Q15 74 31 69L37 77 28 104H8Z" fill="#416271" opacity=".56"/><path d="M80 86Q74 74 57 69L51 77 60 104H82Z" fill="#102a35" opacity=".7"/><path d="M35 51H53V67L44 76 35 67Z" fill="${a.skin}"/><path d="M35 57Q43 65 53 57V64L44 72 35 64Z" fill="#855b4c" opacity=".65"/>
 <path d="M28 63 35 60 44 74 53 60 60 63 52 83 44 76 36 83Z" fill="#182e3d"/><path d="M44 77V104" stroke="#8ca6ae" stroke-width="1.3"/><path d="M9 87 30 82M58 82 79 87" stroke="${a.trim}" stroke-width="4"/><path d="M12 88 29 84M59 84 76 88" stroke="#d6e5dd" stroke-width="1.2" opacity=".65"/><rect x="56" y="92" width="18" height="9" rx="2" fill="#142f37"/><text x="65" y="98.4" fill="#c4e3d6" font-family="sans-serif" text-anchor="middle" font-weight="700" font-size="5.5">УЮТ</text>
 <path d="M${44-faceWidth} 25Q22 26 25 38Q27 44 31 42M${44+faceWidth} 25Q66 26 63 38Q61 44 57 42" fill="${a.skin}" stroke="#96705e" stroke-width="1"/>
 <path d="M${44-faceWidth} 18Q44 7 ${44+faceWidth} 18L${44+faceWidth} 36Q61 46 53 ${chin}Q44 59 35 ${chin}Q27 46 ${44-faceWidth} 36Z" fill="${a.skin}" stroke="#87634f" stroke-width=".7"/>
 <path d="M${44-faceWidth} 23Q31 12 43 14L38 31 35 42 40 54Q28 47 ${44-faceWidth} 36Z" fill="#9b6e57" opacity=".23"/><path d="M47 20Q59 20 59 31L54 41 52 27Z" fill="#ffe4c6" opacity=".36"/>
 <path d="M27 29V18Q28 7 43 7 60 7 62 23L61 32 57 27 56 19Q45 25 32 19L31 30Z" fill="${a.hair}"/>
 <path d="M31 ${eyes-3}q5 -2 10 0M47 ${eyes-3}q5 -2 10 0" fill="none" stroke="${a.hair}" stroke-width="1.8" stroke-linecap="round"/>
 <path d="M32 ${eyes}q4 -2 8 0M48 ${eyes}q4 -2 8 0" fill="none" stroke="#593e36" stroke-width="1.1"/><circle cx="36.5" cy="${eyes+.4}" r="1.6" fill="#39434b"/><circle cx="51.5" cy="${eyes+.4}" r="1.6" fill="#39434b"/><path d="M43 ${eyes+1} 40 ${nose}q4 3 8 0" fill="none" stroke="#9f725b" stroke-width="1.1" stroke-linecap="round"/>
 ${beard?`<path d="M29 40Q34 51 44 52Q54 51 59 40L56 49Q44 60 32 49Z" fill="${a.hair}" opacity=".72"/><path d="M37 41Q44 37 51 41L49 44Q44 41 39 44Z" fill="${a.hair}" opacity=".85"/>`:''}
 <path d="M38 45q6 ${v%2?2:1} 12 0" stroke="#865044" stroke-width="1.3" stroke-linecap="round" fill="none"/><path d="M39 48q5 2 10 0" fill="none" stroke="#f2c2a0" stroke-width=".9"/>
 ${glasses?`<path d="M28 ${eyes-3}h14v8H31q-3 0-3-3Zm18 0h14v5q0 3-3 3H46Zm-4 3h4" fill="#b6d7e6" fill-opacity=".18" stroke="#29404d" stroke-width="1.25"/>`:''}
 <path d="M22 21Q22 5 44 3Q66 5 66 21L64 24H24Z" fill="${a.helmet}" stroke="#233c47" stroke-width="1"/><path d="M26 16Q28 7 42 6L39 12 32 19Z" fill="#f7f6e8" opacity=".38"/><path d="M41 4H47L49 20H39Z" fill="#f0f4dc" opacity=".22"/><path d="M20 21Q44 18 68 21L69 25Q44 28 19 25Z" fill="${a.helmet}" stroke="#203945" stroke-width="1"/><path d="M22 24H66" stroke="#fff" opacity=".36"/><rect x="40" y="13" width="8" height="5" rx="1" fill="#23634e"/><path d="M42 16.5 44 14.4 46 16.5" fill="none" stroke="#e4f3e9" stroke-width=".9"/>
 </svg>`;
}
// Map figures use the same uniform/helmet identity. Front is negative y.
// Their animation is purely visual; the existing simulation supplies phase/time.
export function drawStaffFigure(ctx,p,x,y,size,heading,step=0,working=false){
 const a=staffIdentity(p),s=Math.max(11,Math.min(22,size)),stride=step%2===0?1.6:-1.6;
 ctx.save();ctx.translate(x,y);ctx.rotate(heading);ctx.scale(s/16,s/16);
 ctx.fillStyle='#14222c66';ctx.beginPath();ctx.ellipse(1.2,2,5,7.4,0,0,Math.PI*2);ctx.fill();
 ctx.strokeStyle='#182c36';ctx.lineWidth=2.5;ctx.lineCap='round';
 for(const side of [-1,1]){ctx.beginPath();ctx.moveTo(side*1.7,2.5);ctx.lineTo(side*2.1,6.1+(working?0:side*stride));ctx.stroke();}
 ctx.fillStyle=a.coat;ctx.beginPath();ctx.roundRect(-3.6,-2,7.2,6,2);ctx.fill();
 ctx.strokeStyle=a.trim;ctx.lineWidth=1.3;ctx.beginPath();ctx.moveTo(-3.1,.5);ctx.lineTo(3.1,.5);ctx.stroke();
 ctx.strokeStyle=a.coat;ctx.lineWidth=2;for(const side of [-1,1]){ctx.beginPath();ctx.moveTo(side*3,-.5);ctx.lineTo(side*4.4,working?-3-(step%2):2-side*stride);ctx.stroke();}
 ctx.fillStyle=a.skin;for(const side of [-1,1]){ctx.beginPath();ctx.arc(side*4.4,working?-3-(step%2):2-side*stride,.9,0,Math.PI*2);ctx.fill();}
 ctx.fillStyle=a.helmet;ctx.strokeStyle='#203640';ctx.lineWidth=.65;ctx.beginPath();ctx.ellipse(0,-3.8,3.1,3.5,0,0,Math.PI*2);ctx.fill();ctx.stroke();
 ctx.strokeStyle='#ecf2e6';ctx.globalAlpha=.6;ctx.beginPath();ctx.moveTo(-1.8,-5);ctx.lineTo(1.4,-5.6);ctx.stroke();ctx.globalAlpha=1;
 if(working){ctx.fillStyle='#52636a';ctx.fillRect(4,-4,2,4);}
 ctx.restore();
}
