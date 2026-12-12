const screenImage=document.querySelector('#screen');
const feedback=document.querySelector('#feedback');
const next=document.querySelector('#next');
const options=document.querySelectorAll('[data-service]');
const phases=[
 ['04-dispatch','Выбери бригаду для первого выезда.'],
 ['04-incident-ready','Верно. Б2 готова к выезду. Подтверди отправку.'],
 ['05-vehicle-enroute','Машина в пути. На карте виден маршрут до дома.'],
 ['05-repair','Электрики осмотрели линию и восстанавливают освещение.'],
 ['06-report','Вызов закрыт. В этом примере за смену бригады успели выполнить все три заявки.']
];
let step=0;
function show(id){
 step=id;
 screenImage.src='images/'+phases[id][0]+'.png';
 screenImage.alt=feedback.textContent=phases[id][1];
 next.hidden=!id;
 next.textContent=['','Отправить Б2 →','К работам →','Итоги смены →','Сыграть снова ↻'][id];
 options.forEach(b=>b.disabled=!!id);
}
options.forEach(b=>b.onclick=()=>{
 if(b.dataset.service==='1')show(1);
 else feedback.textContent='У этой бригады другой профиль. Для проверки освещения нужны электрики.';
});
next.onclick=()=>show((step+1)%phases.length);
