// CINEMA_GLASS_JS_4
// Эту функцию запускает Delphi после проверки документа и сеанса.
(function createCinemaGlass(session){
'use strict';
for(const id of ['main','nav','search','side','storage','modal','toast']){
 if(!document.getElementById(id))throw new Error('В разметке отсутствует #'+id);
}
const palettes=[['#392c46','#c08a65','#e8b17d'],['#102236','#6587a7','#dae2db'],['#241e2b','#ad6450','#f3c18d'],['#242b42','#7384a0','#e2b5a0'],['#232741','#9e5b75','#f8ab88'],['#4d3348','#c78c9c','#f3d4be'],['#252d55','#986b9a','#f6d0a2'],['#253b40','#5b8b87','#c7e0d6']];
function art(i){let p=palettes[i%palettes.length];let x=720+(i%3)*110,y=125+(i%4)*40;let motif=i%4===1?`<ellipse cx="${x}" cy="${y}" rx="135" ry="135" fill="#111923"/><ellipse cx="${x}" cy="${y}" rx="205" ry="45" fill="none" stroke="${p[2]}" stroke-width="12" transform="rotate(-18 ${x} ${y})" opacity=".8"/>`:i%4===2?`<g fill="${p[2]}" opacity=".65">${Array.from({length:9},(_,j)=>`<rect x="${510+j*55}" y="${170+(j%3)*26}" width="38" height="300"/>`).join('')}</g>`:`<circle cx="${x}" cy="${y}" r="105" fill="${p[2]}" opacity=".88"/>`;let s=`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1100 560"><defs><linearGradient id="g" x2=".2" y2="1"><stop stop-color="${p[0]}"/><stop offset=".65" stop-color="${p[1]}"/><stop offset="1" stop-color="${p[0]}"/></linearGradient><filter id="n"><feTurbulence type="fractalNoise" baseFrequency=".65" numOctaves="3" stitchTiles="stitch"/></filter></defs><path fill="url(#g)" d="M0 0h1100v560H0z"/>${motif}<path d="M0 360 150 270 290 332 440 230 600 365 770 260 940 320 1100 220V560H0Z" fill="${p[0]}" opacity=".56"/><path d="M0 440Q250 315 480 418T1100 360V560H0Z" fill="${p[0]}" opacity=".86"/><path d="M0 510Q400 400 750 490T1100 420V560H0Z" fill="#121925" opacity=".88"/><g fill="#131a24"><circle cx="795" cy="356" r="11"/><path d="M784 371h21l9 61-12 3-3 37h-12l-2-38-9-5z"/></g><path d="M0 0h1100v560H0z" filter="url(#n)" opacity=".11"/></svg>`;return 'data:image/svg+xml;charset=utf-8,'+encodeURIComponent(s)}
let pendingCommand=null, catalogShown=false;
const $=s=>document.querySelector(s);
const esc=s=>String(s??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const score=f=>f.rating==null?'—':Number(f.rating).toFixed(1).replace('.',',');
const pages=[['home','Главная'],['films','Фильмы'],['genres','Жанры'],['reports','Отчёты']];
let state={films:[],genres:[],total:0}, page='home',query='',genre='',order='default',heroIndex=0, timer;
let images=new Map();
const current=()=>state.films;
const lookup=id=>current().find(f=>f.id===Number(id));
const pic=f=>images.get(f.id)||art(f.id%8);
const meta=f=>[f.year,f.genre,f.duration+' мин',f.format,f.age].filter(Boolean).map(esc).join(' · ');
function notify(s){const t=$('#toast');t.textContent=s;t.classList.remove('hidden');clearTimeout(timer);timer=setTimeout(()=>t.classList.add('hidden'),3600)}
function send(action,value=''){
 if(!catalogShown||pendingCommand)return;
 pendingCommand={session,action,value:String(value)};
}
function filtered(){
 const q=query.toLocaleLowerCase('ru').trim();
 let list=current().filter(f=>(!genre||f.genre===genre)&&[f.title,f.director,f.genre].some(s=>String(s||'').toLocaleLowerCase('ru').includes(q)));
 if(order==='rating')list.sort((a,b)=>(b.rating??-1)-(a.rating??-1));
 if(order==='year')list.sort((a,b)=>b.year-a.year);
 if(order==='title')list.sort((a,b)=>a.title.localeCompare(b.title,'ru'));
 return list;
}
function card(f){return `<label data-tap class="poster" data-detail="${f.id}"><input class="activation" type="checkbox" autocomplete="off" aria-label="${esc(f.title)}"><img src="${pic(f)}" alt=""><span class="rating"><span class="star">★</span> ${score(f)}</span><span class="postertext"><strong>${esc(f.title)}</strong><span>${esc(f.year)} · ${esc(f.genre)}</span></span></label>`}
function stats(list){
 const rated=list.filter(f=>f.rating!=null),avg=rated.length?score({rating:rated.reduce((s,f)=>s+f.rating,0)/rated.length}):'—';
 return '<div class="stats">'+[['Фильмы',list.length],['Жанры в базе',state.genres.length],['Средний рейтинг',avg]].map(([t,v])=>`<div class="glass stat"><span>${t}</span><b>${v}</b></div>`).join('')+'</div>'
}
function side(){
 const best=current().filter(f=>f.rating!=null).sort((a,b)=>b.rating-a.rating).slice(0,3);
 return `<section class="glass side"><div class="head"><h3>Высокий рейтинг</h3><span class="small">TOP 3</span></div>${best.map(f=>`<label data-tap class="mini" data-detail="${f.id}"><input class="activation" type="checkbox" autocomplete="off"><img src="${pic(f)}" alt=""><span class="minitxt"><b>${esc(f.title)}</b><span class="round">›</span></span></label>`).join('')||'<p class="sub">Пока нет оценок</p>'}</section><section class="glass side"><div class="head"><h3>Жанры</h3><label data-tap class="link" data-page="genres"><input class="activation" type="checkbox" autocomplete="off">Все</label></div>${state.genres.slice(0,7).map(g=>`<label data-tap class="genre" data-genre="${esc(g)}"><input class="activation" type="checkbox" autocomplete="off"><span>${esc(g)}</span><span class="small">${current().filter(f=>f.genre===g).length}　›</span></label>`).join('')}</section>`
}
function home(){
 const l=current(),n=l.length,f=l[heroIndex],cards=n>1?l.slice(heroIndex+1).concat(l.slice(0,heroIndex)).slice(0,4):l;
 return `<section class="hero">${f?`<img src="${pic(f)}" alt=""><div class="hero-content"><span class="tag"><span class="dot"></span> В центре внимания</span><h1>${esc(f.title)}</h1><div class="meta"><span class="star">★ ${score(f)}</span><span>${meta(f)}</span></div><p>${esc(f.description||f.director)}</p><div class="actions"><label data-tap class="primary" data-detail="${f.id}"><input class="activation" type="checkbox" autocomplete="off">Подробнее →</label><label data-tap class="secondary" data-edit="${f.id}"><input class="activation" type="checkbox" autocomplete="off">Редактировать</label></div></div>${n>1?`<div class="hero-controls"><span class="rot">${heroIndex+1} / ${n}</span><label data-tap data-step="-1"><input class="activation" type="checkbox" autocomplete="off" aria-label="Предыдущий фильм">‹</label><label data-tap data-step="1"><input class="activation" type="checkbox" autocomplete="off" aria-label="Следующий фильм">›</label></div>`:''}`:`<div class="hero-content"><h1>${state.total?'Нет совпадений':'Ваш кинотеатр'}</h1><label data-tap class="primary" data-cmd="${state.total?'reset':'add'}"><input class="activation" type="checkbox" autocomplete="off">${state.total?'Сбросить фильтры':'Добавить фильм'}</label></div>`}</section><section class="section"><div class="head"><h2>Коллекция фильмов</h2><label data-tap class="link" data-page="films"><input class="activation" type="checkbox" autocomplete="off">Смотреть все →</label></div><div class="cards">${cards.map(card).join('')||'<div class="empty">Пока пусто</div>'}</div></section><section class="section"><div class="head"><h2>Обзор каталога</h2><span class="small">Текущие данные</span></div>${stats(l)}</section>`
}
function catalog(){
 const l=filtered();
 return `<div class="page"><div class="eyebrow">Библиотека</div><h1 class="page-title">Каталог фильмов</h1><div class="sub">Найдено ${l.length} из ${current().length}</div><div class="toolbar"><select id="filter" aria-label="Жанр"><option value="">Все жанры</option>${state.genres.map(g=>`<option ${g===genre?'selected':''}>${esc(g)}</option>`).join('')}</select><select id="sort" aria-label="Сортировка">${[['default','Порядок каталога'],['rating','По рейтингу'],['year','По году'],['title','По названию']].map(([v,t])=>`<option value="${v}" ${v===order?'selected':''}>${t}</option>`).join('')}</select><label data-tap class="link" data-clear><input class="activation" type="checkbox" autocomplete="off">Сбросить</label><span class="spacer"></span><label data-tap class="primary" data-cmd="add"><input class="activation" type="checkbox" autocomplete="off">＋ Добавить фильм</label></div><div class="cards catalog">${l.map(card).join('')||'<div class="glass empty">Ничего не найдено. Измените запрос или сбросьте фильтры.</div>'}</div></div>`
}
function genres(){return `<div class="eyebrow">Справочник</div><h1 class="page-title">Жанры</h1><p class="sub">Выберите жанр, чтобы открыть фильмы.</p><div class="glass list">${state.genres.map(g=>`<div class="listrow"><div><b>${esc(g)}</b><div class="small">Фильмов · ${current().filter(f=>f.genre===g).length}</div></div><label data-tap class="secondary" data-genre="${esc(g)}"><input class="activation" type="checkbox" autocomplete="off">Открыть →</label></div>`).join('')||'<div class="empty">Жанров пока нет</div>'}</div>`}
function reports(){
 const l=filtered();
 return `<div class="eyebrow">Аналитика</div><h1 class="page-title">Отчёты</h1><div class="sub">Текущая выборка · ${l.length} из ${current().length} ${[genre,query.trim()].filter(Boolean).map(t=>' · '+esc(t)).join('')}</div><div class="toolbar"><label data-tap class="primary" data-out="report"><input class="activation" type="checkbox" autocomplete="off" ${l.length?'':'disabled'}>Создать отчёт</label><label data-tap class="secondary" data-out="csv"><input class="activation" type="checkbox" autocomplete="off" ${l.length?'':'disabled'}>Экспорт CSV ↓</label><label data-tap class="secondary" data-out="xlsx"><input class="activation" type="checkbox" autocomplete="off" ${l.length?'':'disabled'}>Excel ↓</label><label data-tap class="link" data-clear><input class="activation" type="checkbox" autocomplete="off">Сбросить</label></div>${stats(l)}<section class="section glass report"><h2>Распределение по жанрам</h2>${state.genres.map(g=>{let n=l.filter(f=>f.genre===g).length;return `<div class="listrow"><div class="head"><span>${esc(g)}</span><b>${n}</b></div><div class="reportbar"><i style="width:${l.length?n/l.length*100:0}%"></i></div></div>`}).join('')}</section>`
}
function render(){
 $('#nav').innerHTML=pages.map(([k,t])=>`<label data-tap class="${page===k?'active':''}" data-page="${k}"><input class="activation" type="checkbox" autocomplete="off">${t}</label>`).join('');
 $('#side').innerHTML=side();
 const scope=current().length!==state.total?`<div id="notice" class="glass"><span>Отбор в таблице · ${current().length} из ${state.total}</span><label data-tap class="link" data-cmd="reset"><input class="activation" type="checkbox" autocomplete="off">Показать все</label></div>`:'';
 $('#main').innerHTML=scope+({home,films:catalog,genres,reports}[page])();
 if($('#search').value!==query)$('#search').value=query;
}
function detail(f){
 if(!f)return;
 const d=$('#modal');
 d.innerHTML=`<div class="modal-inner"><div class="head"><h2>${esc(f.title)}</h2><label data-tap class="close" data-close><input class="activation" type="checkbox" autocomplete="off" aria-label="Закрыть">×</label></div><img class="detailpic" src="${pic(f)}" alt=""><div class="meta"><span class="star">★ ${score(f)}</span><span>${meta(f)}</span></div><p>${esc(f.description)}</p><p class="sub">Режиссёр · ${esc(f.director)}<br>${esc(f.country)}${f.fav?'　♡ Избранное':''}</p><div class="actions"><label data-tap class="primary" data-edit="${f.id}"><input class="activation" type="checkbox" autocomplete="off">Редактировать</label><label data-tap class="danger" data-del="${f.id}"><input class="activation" type="checkbox" autocomplete="off">Удалить</label></div></div>`;
 if(!d.open)d.showModal();
}
function showData(data){
 const old=current()[heroIndex]?.id;
 state=data;images.clear();
 for(const f of current())if(f.poster)images.set(f.id,f.poster);
 const chosen=old??current().find(f=>f.id===8)?.id;
 heroIndex=Math.max(0,current().findIndex(f=>f.id===chosen));
 if(!state.genres.includes(genre))genre='';
 $('#storage').textContent='Delphi VCL · Microsoft Access';
 render();
}
function receive(m){
 if(m.type==='data'){
   pendingCommand=null;
   for(const el of document.querySelectorAll('.activation:checked'))el.checked=false;
   showData(m.data);
   catalogShown=true;
 }
 if(m.type==='notice')notify(m.text);
}
const output=kind=>{if(kind==='add'){send('add');return}const l=filtered();if(!l.length){notify('Нет фильмов в выборке');return}send(kind,l.map(f=>f.id).join(','))};
function activate(d){
 if('page' in d){page=d.page;if(['home','genres'].includes(page)){query='';genre=''}render();window.scrollTo(0,0)}
 else if('genre'in d){page='films';query='';genre=d.genre;render();window.scrollTo(0,0)}
 else if('clear'in d){order='default';query='';genre='';render()}
 else if('detail'in d)detail(lookup(d.detail));
 else if('step'in d){heroIndex=(heroIndex+Number(d.step)+current().length)%current().length;render()}
 else if('close'in d)$('#modal').close();
 else if('edit'in d||'del'in d){$('#modal').close();send('edit'in d?'edit':'delete',d.edit??d.del)}
 else if('cmd'in d)send(d.cmd);
 else if('out'in d)output(d.out);
}

// Событие input даёт быстрый отклик. Если WebView2 не вызывает обработчики,
// Delphi вызывает ту же функцию из poll(). Один флажок читается один раз.
function readControls(){
 if(!catalogShown)return;
 const mark=$('input.activation:checked');
 let action=null;
 if(mark){
   mark.checked=false;
   const label=mark.parentElement;
   if(!mark.disabled && label && label.hasAttribute('data-tap'))action=label.dataset;
 }
 const field=$('#search'), filter=$('#filter'), sort=$('#sort');
 const text=field.value;
 const newGenre=filter?filter.value:genre;
 const newOrder=sort?sort.value:order;
 const typed=text!==query;
 const changed=typed||newGenre!==genre||newOrder!==order;
 if(changed){
   query=text; genre=newGenre; order=newOrder;
   if(typed)page='films';
   render();
   if(typed)window.scrollTo(0,0);
 }
 if(action)activate(action);
}
function safelyRead(){
 try{readControls()}
 catch(err){pendingCommand={session,action:'inputError',value:String(err).slice(0,190)}}
}
document.addEventListener('input',safelyRead,true);
document.addEventListener('change',safelyRead,true);
document.addEventListener('dragover',e=>e.preventDefault());
document.addEventListener('drop',e=>e.preventDefault());
document.addEventListener('keydown',e=>{
 if(e.ctrlKey&&e.key.toLowerCase()==='f'){e.preventDefault();$('#search').focus()}
 else if(e.key==='Enter'&&e.target.matches('input.activation')&&!e.repeat){
   e.preventDefault();e.target.click();
 }
});
function poll(){
 safelyRead();
 const cmd=pendingCommand;
 pendingCommand=null;
 return cmd;
}
return Object.freeze({session,receive,output,poll});
})
