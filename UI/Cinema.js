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
const pages=[['home','Главная'],['films','Фильмы'],['genres','Жанры'],['reports','Отчёты'],['sql','SQL-запросы'],['oop','Практика ООП']];
let studio=false;
let state={films:[],genres:[],total:0}, page='home',query='',genre='',order='default',heroIndex=0, timer;
let images=new Map();
const current=()=>state.films;
const lookup=id=>current().find(f=>f.id===Number(id));
const pic=f=>images.get(f.id)||art(f.id%8);
// A backdrop fills the stage. Portraits keep their aspect ratio and native size.
function stageArt(f,cls){
 const thumb=esc(pic(f));
 const src=esc(f.backdrop||f.posterFull||pic(f));
 return '<div class="'+cls+(f.backdrop?' landscape':' portrait')+'">'+
  '<img class="ambient" alt="" src="'+thumb+'">'+
  '<img class="featured-art" alt="" src="'+src+'" data-film-art="'+Number(f.id)+'"></div>';
}
document.addEventListener('error',e=>{
 const img=e.target;
 if(!(img instanceof HTMLImageElement)||!img.hasAttribute('data-film-art'))return;
 const f=lookup(img.dataset.filmArt);
 if(!f)return;
 const box=img.parentElement;
 if(box.classList.contains('landscape')){
  box.classList.replace('landscape','portrait');
  if(f.posterFull){img.src=f.posterFull;return}
 }
 img.removeAttribute('data-film-art');
 img.src=pic(f);
},true);
function notify(s){const t=$('#toast');t.textContent=s;t.classList.remove('hidden');clearTimeout(timer);timer=setTimeout(()=>t.classList.add('hidden'),3600)}
function send(action,value=''){
 if(!catalogShown||pendingCommand)return;
 pendingCommand={session,action,value:String(value)};
}
// Состояние вкладки «Фильмы». Переключение вида не меняет выборку.
let layout='tiles', showFilters=false, savedOnly=false;
const facets={year:'',rating:'',duration:'',format:'',age:'',country:''};
const facetKeys=Object.keys(facets);
const sorts=[['default','Порядок каталога'],['rating','Сначала лучшие'],['title','Название А–Я'],['year','Сначала новые'],['short','Сначала короткие'],['long','Сначала длинные']];
const ratings=[['8','От 8,0'],['7','От 7,0'],['6','От 6,0'],['none','Нет оценки']];
const lengths=[['under','До 2 ч'],['middle','От 2 ч до 2 ч 30 мин'],['over','От 2 ч 30 мин']];
const canon=s=>String(s??'').toLocaleLowerCase('ru').replace(/ё/g,'е').trim();
const countries=f=>String(f.country||'').split(/[,;]/).map(s=>s.trim()).filter(Boolean);
const alphabet=new Intl.Collator('ru',{numeric:true,sensitivity:'base'});
function resetCatalog(){
 genre='';query='';savedOnly=false;order='default';
 for(const key of facetKeys)facets[key]='';
}
function filtered(){
 const terms=canon(query).split(/\s+/).filter(Boolean);
 const list=current().filter(f=>{
  if(genre&&genre!==f.genre||savedOnly&&!f.fav)return false;
  if(facets.year&&String(f.year)!==facets.year)return false;
  if(facets.format&&f.format!==facets.format||facets.age&&f.age!==facets.age)return false;
  if(facets.country&&!countries(f).includes(facets.country))return false;
  if(facets.rating==='none'?f.rating!=null:facets.rating&&(f.rating==null||f.rating<Number(facets.rating)))return false;
  if(facets.duration){
   const m=Number(f.duration);
   if(!(m>0))return false;
   if((m<120?'under':m<150?'middle':'over')!==facets.duration)return false;
  }
  if(!terms.length)return true;
  const text=canon([f.title,f.director,f.genre,f.country,f.year].join(' '));
  return terms.every(t=>text.includes(t));
 });
 if(order==='rating')list.sort((a,b)=>(b.rating??-1)-(a.rating??-1));
 if(order==='year')list.sort((a,b)=>b.year-a.year);
 if(order==='title')list.sort((a,b)=>alphabet.compare(a.title,b.title));
 if(order==='short'||order==='long')list.sort((a,b)=>a.duration&&b.duration?(a.duration-b.duration)*(order==='short'?1:-1):Number(!!b.duration)-Number(!!a.duration));
 return list;
}
function chosenFilters(){
 const chips=[];
 if(query.trim())chips.push(['search','«'+query.trim()+'»']);
 if(genre)chips.push(['genre',genre]);
 if(savedOnly)chips.push(['fav','Избранное']);
 for(const k of facetKeys){
  const v=facets[k];
  if(!v)continue;
  const label=k==='rating'?(v==='none'?'Нет оценки':'★ от '+v+',0'):k==='duration'?lengths.find(p=>p[0]===v)?.[1]:v;
  chips.push([k,label||v]);
 }
 return chips;
}
function homeCard(f,mark=''){return '<label data-tap class="home-movie" data-detail="'+f.id+'"><input class="activation" type="checkbox" autocomplete="off" aria-label="'+esc(f.title)+'"><span class="home-thumb"><img loading="lazy" decoding="async" src="'+esc(pic(f))+'" alt="">'+(mark?'<i class="home-badge">'+esc(mark)+'</i>':'')+'</span><strong>'+esc(f.title)+'</strong><small>'+(f.year?esc(f.year)+' · ':'')+esc(f.genre||'')+'</small></label>'}
// Главная страница читает ту же выборку, которую прислал Delphi.
let homeGenreFilter='';
let batch=24;
const paths={
 home:'M3 11 12 3l9 8v10h-6v-7H9v7H3Z', code:'M7 7l-5 5 5 5M17 7l5 5-5 5M14 4l-4 16',
 tiles:'M3 3h7v7H3zM14 3h7v7h-7zM3 14h7v7H3zM14 14h7v7h-7z',
 rows:'M3 5h2m4 0h12M3 12h2m4 0h12M3 19h2m4 0h12',
 down:'M6 9l6 6 6-6',
 sort:'M3 5h15M3 11h10M3 17h6M19 10v11m-4-4 4 4 4-4',
 tune:'M3 6h4m4 0h10M3 18h10m4 0h4M11 6a2 2 0 1 1-4 0 2 2 0 1 1 4 0M17 18a2 2 0 1 1-4 0 2 2 0 1 1 4 0',
 cross:'M6 6l12 12M6 18 18 6',
 trash:'M3 6h18M9 6V3h6v3M5 6l1 15h12l1-15M10 10v7m4-7v7',
 genres:'M3 4h7v6H3zM14 4h7v6h-7zM3 14h7v6H3zM14 14h7v6h-7z',
 prev:'M15 5l-7 7 7 7', next:'M9 5l7 7-7 7',
 arrow:'M4 12h16m-6-6 6 6-6 6',
 heart:'M12 21C8 18 2 14 2 8.5a5 5 0 0 1 10-1 5 5 0 0 1 10 1C22 14 16 18 12 21Z',
 edit:'M14 5l5 5M4 20l4-1L21 6l-4-4L4 15z',
 plus:'M5 12h14M12 5v14', film:'M3 4h18v16H3zM7 4v16m10-16v16M3 9h4m10 0h4M3 15h4m10 0h4',
 clock:'M12 7v5l3 2M22 12a10 10 0 1 1-20 0 10 10 0 1 1 20 0',
 graph:'M4 20V9m8 11V4m8 16v-7'
};
function icon(id){
 return '<svg class="ico" viewBox="0 0 24 24" width="17" height="17" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="'+paths[id]+'"/></svg>';
}
function tap(type,value,cls,body,title){
 return '<label data-tap class="'+cls+'" data-'+type+'="'+esc(value)+'"><input class="activation" type="checkbox" autocomplete="off" aria-label="'+esc(title)+'">'+body+'</label>';
}
function minutes(m){
 m=Number(m);
 if(!Number.isFinite(m)||m<=0)return '';
 return m<60?m+' мин':Math.floor(m/60)+' ч '+String(m%60).padStart(2,'0')+' мин';
}
let pausedBanner=false,heroNode=null,mediaNode=null,lap=0,lastTick=0,attempted=false,waiting=0;
function removePreview(){
 const v=mediaNode;mediaNode=null;waiting=0;
 if(!v)return;
 if(v.tagName==='VIDEO'){v.onplaying=v.onerror=null;v.pause();v.removeAttribute('src');v.load()}
 v.remove();
 heroNode?.classList.remove('yt-active','mp-active');
}
let previousSlide=null;
function clearPreviousSlide(){
 if(!previousSlide)return;
 const {node,animation,timer}=previousSlide;
 previousSlide=null;
 clearTimeout(timer);
 animation.cancel();
 node.remove()
}
function resetBanner(){
 clearPreviousSlide();
 removePreview();heroNode=null;lap=0;lastTick=0;attempted=false;waiting=0
}
function advanceBanner(n){
 const count=current().length;
 if(!count)return;
 const host=$('#featured'),old=$('#hb');
 const smooth=n&&count>1&&old&&old.animate&&prefs.motion!=='off'&&
   !window.matchMedia('(prefers-reduced-motion: reduce)').matches;
 clearPreviousSlide();
 // Retain the last muted frame during the dissolve. Never keep a live iframe.
 if(smooth&&mediaNode?.tagName==='VIDEO'&&old.contains(mediaNode)){
  mediaNode.onplaying=mediaNode.onerror=null;
  mediaNode.pause();mediaNode=null
 }
 resetBanner();
 heroIndex=((heroIndex+n)%count+count)%count;
 if(!smooth){host.innerHTML=banner();return}
 const before=old.offsetHeight;
 host.style.position='relative';
 old.id='prevSlide';
 old.querySelectorAll('[id]').forEach(el=>el.id=el.id.replace('hb','prevSlide'));
 old.querySelectorAll('[data-step]').forEach(el=>el.removeAttribute('data-step'));old.setAttribute('aria-hidden','true');
 old.setAttribute('inert','');
 old.querySelectorAll('input,button').forEach(el=>el.disabled=true);
 Object.assign(old.style,{position:'absolute',left:'0',top:'0',width:'100%',height:before+'px',pointerEvents:'none',overflow:'hidden'});
 host.insertAdjacentHTML('beforeend',banner());
 const fresh=$('#hb');
 heroNode=fresh;
 old.animate([{opacity:1},{opacity:0}],{duration:620,easing:'ease-in-out',fill:'forwards'});
 old.querySelector('.hero-content').animate([{opacity:1},{opacity:0}],{duration:250,fill:'forwards'});
 fresh.querySelector('.hero-content').animate([{opacity:0},{opacity:1}],{delay:180,duration:450,fill:'backwards'});
 const animation=fresh.animate([{opacity:0},{opacity:1}],{duration:650,easing:'ease-in-out'});
 const finish=()=>{if(previousSlide?.node===old)clearPreviousSlide()};
 previousSlide={node:old,animation,timer:setTimeout(finish,850)};
 animation.onfinish=finish
}
function heroMedia(f,ytOnly=false){
 if(!heroNode||!f)return;
 if(!ytOnly&&f.clipURL){
  const v=document.createElement('video');
  v.className='hb-video';v.muted=true;v.defaultMuted=true;v.volume=0;v.loop=true;v.playsInline=true;
  v.setAttribute('aria-hidden','true');
  v.onplaying=()=>{if(mediaNode===v){heroNode.classList.add('mp-active');waiting=0}};
  v.onerror=()=>{if(mediaNode===v){removePreview();heroMedia(f,true)}};
  mediaNode=v;heroNode.appendChild(v);v.src=f.clipURL;waiting=Date.now();
  v.play().catch(()=>{if(v.onerror)v.onerror()});return
 }
 if(!f.youtubeFrame||!/^http:\/\/127\.0\.0\.1:\d+\/[A-Za-z0-9-]+$/.test(f.youtubeFrame))return;
 const host=heroNode.querySelector('.fd-frame, #hb-frame');
 if(!host||host.clientWidth<200||host.clientHeight<200)return;
 const r=host.getBoundingClientRect();
 if(Math.min(r.bottom,window.innerHeight)-Math.max(0,r.top)<=r.height/2){attempted=false;return}
 const frame=document.createElement('iframe');
 frame.tabIndex=-1;frame.title='Трейлер · '+f.title;frame.allow='autoplay; encrypted-media; fullscreen';frame.allowFullscreen=true;
 mediaNode=frame;waiting=Date.now();
 frame.src=f.youtubeFrame+'?preview=1';host.appendChild(frame);
}
if(window.addEventListener)window.addEventListener('message',event=>{
 const v=mediaNode;
 if(!v||v.tagName!=='IFRAME'||event.source!==v.contentWindow||event.origin!==new URL(v.src).origin)return;
 if(event.data==='cinema-playing'){waiting=0;heroNode?.classList.add('yt-active')}
 if(event.data==='cinema-failed')removePreview()
});
function bannerTick(){
 const modal=$('#modal');
 const detailView=modal.open;
 const node=detailView?modal.querySelector('.fd[data-tab="about"] .fd-art'):page==='home'?$('#hb'):null;
 if(!catalogShown||!node||document.hidden||playing||!current().length){if(heroNode)resetBanner();return}
 if(!node||!node.getBoundingClientRect)return;
 if(node!==heroNode){resetBanner();heroNode=node}
 const rect=node.getBoundingClientRect();
 if(Math.min(rect.bottom,window.innerHeight)-Math.max(0,rect.top)<=rect.height/2){
  if(mediaNode)removePreview();
  attempted=false;lastTick=0;return
 }
 if(detailView?node.closest('.fd').dataset.paused==='yes':pausedBanner)return;
 const now=Date.now();
 if(lastTick)lap+=Math.min(500,Math.max(now-lastTick,0));
 lastTick=now;
 const ms=Number(prefs.rotate)*1000;
 if(!detailView&&ms&&current().length>1){
  const bar=$('#hb-progress');if(bar)bar.style.transform='scaleX('+Math.min(1,lap/ms)+')';
  if(lap>=ms&&!node.contains(document.activeElement)&&!node.querySelector('label:hover')){
   advanceBanner(1);return
  }
 }
 if(!attempted&&prefs.preview==='on'&&lap>=450){
  attempted=true;heroMedia(detailView?lookup(node.closest('.fd').dataset.movie):current()[heroIndex])
 }
 if(waiting&&now-waiting>8500)removePreview();
}
if(typeof setInterval==='function')setInterval(bannerTick,150);

function banner(){
 const list=current(),n=list.length,f=list[heroIndex];
 if(!f)return '<section class="cinema-hero"><div class="cinema-copy"><h1>Ваш кинотеатр</h1>'+tap('cmd',state.total?'reset':'add','home-watch',state.total?'Сбросить отбор':'Добавить фильм','Открыть каталог')+'</div></section>';
 const facts=(f.rating==null?'':'<b class="star">★ '+score(f)+'</b>')+[f.genre,f.year,minutes(f.duration),f.age].filter(Boolean).map(x=>'<span>'+esc(x)+'</span>').join('');
 const start=Math.floor(heroIndex/6)*6;
 const dots=n<2?'':list.slice(start,start+6).map((film,i)=>{
   const index=start+i, active=index===heroIndex;
   const timed=active&&!pausedBanner&&Number(prefs.rotate)>0;
   const dot='<span class="dot-track">'+(timed?'<i id="hb-progress"></i>':'')+'</span>';
   return tap('jump',index,'hero-dot'+(active?' active':''),dot,(index+1)+' из '+n+' · '+film.title);
 }).join('');
 const arrows=n<2?'':tap('step',-1,'',icon('prev'),'Назад')+tap('step',1,'',icon('next'),'Вперёд');
 const pause=prefs.rotate!=='0'||prefs.preview==='on'?tap('hbpause',1,'',pausedBanner?'▶':'Ⅱ',pausedBanner?'Продолжить':'Пауза'):'';
 return '<section id="hb" class="cinema-hero">'+stageArt(f,'keyart')+'<div id="hb-frame"></div><div class="cinema-shade"></div>'+
 '<div class="hero-content cinema-copy"><h1 class="'+(f.title.length>29?'long-title':'')+'">'+esc(f.title)+'</h1><div class="cinema-meta">'+facts+'</div><p>'+esc(f.description||f.director||'')+'</p>'+
 tap('detail',f.id,'home-watch','Перейти к фильму '+icon('arrow'),f.title)+'</div><div class="film-switch"><div class="hero-dots">'+dots+'</div><div class="film-arrows">'+pause+arrows+'</div></div></section>';
}
function home(){
 const sorted=current().slice().sort((a,b)=>(Number(b.year)||0)-(Number(a.year)||0)||(b.rating??-1)-(a.rating??-1));
 if(!state.genres.includes(homeGenreFilter))homeGenreFilter='';
 const picks=sorted.slice(0,6);
 const chips=tap('homegenre','','home-genre'+(homeGenreFilter===''?' active':''),'Все жанры','Показать фильмы всех жанров')+
  state.genres.map(g=>tap('homegenre',g,'home-genre'+(homeGenreFilter===g?' active':''),esc(g),'Показать жанр '+g)).join('');
 const rows=state.genres.map(g=>{
  const list=sorted.filter(f=>f.genre===g);
  const hidden=homeGenreFilter&&homeGenreFilter!==g?' hidden':'';
  const cards=list.slice(0,batch).map(f=>homeCard(f)).join('');
  return '<section class="home-genre-row"'+hidden+' data-rowgenre="'+esc(g)+'" id="home-genre-'+esc(g)+'"><div class="head home-row-head"><h2>'+esc(g)+'</h2><span class="home-count">'+list.length+'</span>'+tap('genre',g,'link','Все '+icon('arrow'),'Открыть каталог жанра «'+g+'»')+'</div><div class="home-row-cards">'+(cards||'<div class="home-empty">В этом жанре пока нет фильмов.</div>')+'</div></section>';
 }).join('');
 return '<section class="home-showcase"><div id="featured">'+banner()+'</div>'+
  '<section class="home-picks"><div class="home-row-head"><h2>Новинки и популярное</h2>'+tap('page','films','home-all','Весь каталог '+icon('arrow'),'Открыть весь каталог')+'</div><div class="home-pick-cards">'+(picks.map(f=>homeCard(f)).join('')||'<div class="home-empty">Добавьте фильмы в каталог.</div>')+'</div></section></section>'+
  '<section class="section home-genre-nav"><div class="head home-row-head"><h2>Жанры</h2></div><div class="home-genre-chips">'+chips+'</div></section>'+
  '<div class="home-genre-rows">'+rows+'</div>';
}
function catalogItem(f){
 const row=layout==='rows';
 const rate=f.rating==null?'—':'<span aria-hidden="true">★</span> '+score(f);
 const year=esc(f.year||'');
 const favorite=f.fav?'<span class="cat-heart" title="В избранном">'+icon('heart')+'</span>':'';
 const rating='<span class="cat-score" aria-label="Рейтинг '+score(f)+'">'+rate+'</span>';
 const picture='<img src="'+esc(pic(f))+'" alt="" decoding="async" loading="lazy">';
 const media='<span class="cat-cover">'+picture+(row?'':rating+favorite+'<span class="cat-jump">'+icon('arrow')+'</span>')+'</span>';
 const title='<strong>'+esc(f.title)+'</strong>';
 const subtitle=[year,esc(f.genre),esc(minutes(f.duration))].filter(Boolean).join(' · ');
 const facts=row?'<span class="cat-title">'+title+'<small>'+[year,esc(f.age),esc(f.format)].filter(Boolean).join(' · ')+'</small></span>'+
  '<span class="cat-by">'+esc(f.director||'—')+'</span><span class="cat-type">'+esc(f.genre||'—')+'</span>'+
  '<span class="cat-runtime">'+esc(minutes(f.duration)||'—')+'</span>'+rating+'<span class="cat-open">'+(favorite||icon('next'))+'</span>':
  '<span class="cat-title">'+title+'<small>'+subtitle+'</small></span>';
 return tap('detail',f.id,'cat-item',media+facts,[f.title,f.year,f.genre,f.fav?'В избранном':''].filter(Boolean).join(', '));
}
function optionsFor(key,placeholder){
 const values=new Set();
 for(const f of current()){
  const items=key==='country'?countries(f):[String(f[key]??'')];
  for(const x of items)if(x)values.add(x);
 }
 if(facets[key])values.add(facets[key]);
 const ordered=[...values].sort(alphabet.compare);
 if(key==='year')ordered.reverse();
 return [['',placeholder],...ordered.map(x=>[x,x])];
}
function catSelect(id,name,value,options,symbol=''){
 const items=options.map(([k,title])=>'<option value="'+esc(k)+'"'+(value===k?' selected':'')+'>'+esc(title)+'</option>').join('');
 return '<div class="cat-field'+(symbol?' with-icon':'')+'">'+(symbol?icon(symbol):'')+
  '<select id="'+id+'" aria-label="'+esc(name)+'">'+items+'</select>'+icon('down')+'</div>';
}
function extraControls(){
 if(!showFilters)return '';
 const fields=[
  ['year','Год',optionsFor('year','Все годы')],
  ['rating','Рейтинг',[['','Любой рейтинг'],...ratings]],
  ['duration','Длительность',[['','Любая'],...lengths]],
  ['format','Формат',optionsFor('format','Все форматы')],
  ['age','Возраст',optionsFor('age','Все категории')],
  ['country','Страна',optionsFor('country','Все страны')]
 ];
 return '<div class="cat-more">'+fields.map(([k,name,options])=>'<div><label for="cat-'+k+'">'+name+'</label>'+
  catSelect('cat-'+k,name,facets[k],options)+'</div>').join('')+'</div>';
}
function catalog(){
 const list=filtered(),chips=chosenFilters();
 const n=facetKeys.filter(k=>facets[k]).length;
 const heading='<header class="cat-header"><div class="cat-heading"><h1>'+ (savedOnly?'Избранное':genre?esc(genre):'Фильмы')+'</h1>'+
  '<span role="status" class="cat-count">Найдено '+list.length+' из '+current().length+'</span></div>'+
  '<div class="cat-actions">'+tap('page','reports','cat-reports',icon('graph')+'<span>В отчёты</span>','Отчёты по выборке')+
  tap(genre?'addgenre':'cmd',genre||'add','primary cat-add',icon('plus')+'Добавить фильм',genre?'Добавить фильм в жанр «'+genre+'»':'Добавить фильм')+'</div></header>';
 const switcher='<div class="cat-switch">'+[['tiles','tiles','Постеры'],['rows','rows','Список']].map(([v,i,t])=>
  tap('layout',v,'cat-mode'+(layout===v?' selected':''),icon(i)+'<span>'+t+'</span>',t)).join('')+'</div>';
 const toolbar='<div class="panel cat-panel"><div class="cat-bar">'+
  catSelect('filter','Жанр',genre,[['','Все жанры'],...state.genres.map(g=>[g,g])])+
  catSelect('sort','Сортировка',order,sorts,'sort')+
  tap('facets','toggle','cat-toggle'+(showFilters||n?' selected':''),icon('tune')+'Фильтры'+(n?'<b>'+n+'</b>':''),showFilters?'Скрыть фильтры':'Дополнительные фильтры')+
  tap('catalogfav','toggle','cat-toggle cat-like'+(savedOnly?' selected':''),icon('heart')+'<span>Избранное</span>',savedOnly?'Показать все фильмы':'Только избранное')+
  switcher+'</div>'+extraControls()+'</div>';
 const active=chips.length||order!=='default'?'<div class="cat-picks">'+chips.map(([key,title])=>
  tap('unpick',key,'cat-chip','<span>'+esc(title)+'</span>'+icon('cross'),'Убрать фильтр '+title)).join('')+
  tap('clear','all','link cat-reset','Сбросить всё','Сбросить фильтры и сортировку')+'</div>':'';
 const heads=layout==='rows'?'<div class="cat-labels" aria-hidden="true"><span>Фильм</span><span>Режиссёр</span><span>Жанр</span><span>Длительность</span><span>Рейтинг</span></div>':'';
 const empty='<div class="panel cat-empty">'+icon(savedOnly?'heart':'film')+
  '<h2>'+(current().length?(savedOnly?'Нет избранных в выборке':'Фильмы не найдены'):'Здесь пока нет фильмов')+'</h2>'+
  (chips.length?tap('clear','all','secondary','Сбросить фильтры','Сбросить фильтры'):current().length!==state.total?tap('cmd','reset','secondary','Снять отбор в таблице','Показать все фильмы'):'')+'</div>';
 return '<section id="film-library">'+heading+toolbar+active+(list.length?
  '<div class="cat-results '+layout+'">'+heads+list.map(catalogItem).join('')+'</div>':empty)+'</section>';
}
// Жанры читаем из справочника. Учитываются и жанры, пока не имеющие фильмов.
let groupMode='all',groupQuery='',groupSort='size',fromGenres=false;
const genreArt=new Map([
 ['фантастика',['orbit','125,179,255']],
 ['драма',['masks','250,161,178']],
 ['комедия',['smile','255,199,112']],
 ['боевик',['bolt','255,138,101']],
 ['триллер',['eye','148,184,209']],
 ['ужасы',['ghost','245,113,153']],
 ['приключения',['peaks','101,218,194']],
 ['фэнтези',['magic','211,150,255']],
 ['мультфильм',['balloon','252,181,96']]
]);
Object.assign(paths,{
 orbit:'M19 12a7 7 0 1 1-14 0 7 7 0 0 1 14 0ZM5 12C-5 21 7 19 15 14S25 4 18 7',
 masks:'M3 4q5 3 10 0v8q-5 10-10 0zM6 9h.1m4 0h.1M6 12q2 3 4 0m6-3 5-1v8q-3 6-9 3l-1-1m4-1q1-2 3 0',
 smile:'M22 12a10 10 0 1 1-20 0 10 10 0 0 1 20 0M8 10V9m8 1V9m-9 5q5 7 10 0',
 bolt:'M14 2 4 14h7l-1 8 10-12h-7z',
 eye:'M2 12Q12-3 22 12 12 27 2 12Zm13 0a3 3 0 1 1-6 0 3 3 0 1 1 6 0Z',
 ghost:'M4 21V10a8 8 0 0 1 16 0v11l-4-3-4 3-4-3zM9 10v2m6-2v2',
 peaks:'M2 20 10 4l8 16zM14 12l3-5 5 13h-4M7 10l3 2 3-2',
 magic:'m3 18 11-11 3 3L6 21zM11 10l3 3M6 3v5M3.5 5.5h5m10 9v6M16 17.5h5M20 2v4m-2-2h4',
 balloon:'M19 9a7 7 0 0 0-14 0c0 4 4 8 7 8s7-4 7-8ZM12 17l-2 2h4l-2-2m0 2q3 1 0 3M9 8q0-2 2-2'
});
function filmCount(n){
 const end=n%10, teens=n%100;
 return n+' '+(teens>=11&&teens<=14?'фильмов':end===1?'фильм':end>=2&&end<=4?'фильма':'фильмов');
}
function genreTile(group,scoped){
 const name=group.name, films=group.films;
 const [symbol,rgb]=genreArt.get(canon(name))||['film','159,207,236'];
 const count=films.length?filmCount(films.length):scoped?'Нет в выборке':'Пока нет фильмов';
 const content=(films.length?'<img class="genre-still" alt="" loading="lazy" src="'+esc(films[0].backdrop||pic(films[0]))+'">':'')+
  '<span class="genre-caption"><strong>'+esc(name)+'</strong><small>'+count+icon('arrow')+'</small></span>';
 return '<article class="g-tile'+(!films.length?' vacant':'')+'" style="--tint:'+rgb+'">'+
  tap('genre',name,'g-hit',content,name+' · '+count)+
  genrePencil(name)+tap('addgenre',name,'g-plus',icon('plus'),'Добавить фильм в жанр «'+name+'»')+'</article>';
}
function genres(){
 const scoped=current().length!==state.total;
 const buckets=new Map(state.genres.map(name=>[name,[]]));
 for(const f of current())buckets.get(f.genre)?.push(f);
 const all=Array.from(buckets,([name,films])=>({name,films}));
 const used=all.filter(g=>g.films.length>0).length;
 const q=canon(groupQuery);
 const groups=all.filter(g=>canon(g.name).includes(q)&&
  (groupMode==='all'||(groupMode==='used'?g.films.length>0:g.films.length===0)));
 for(const g of groups)g.films.sort((a,b)=>Number(!!b.poster)-Number(!!a.poster)||(b.rating??-1)-(a.rating??-1));
 groups.sort((a,b)=>(groupSort==='size'?b.films.length-a.films.length:0)||alphabet.compare(a.name,b.name));
 const modes=[['all','Все',all.length],['used','С фильмами',used],['empty',scoped?'Без совпадений':'Пустые',all.length-used]];
 const tabs=modes.map(([v,t,n])=>tap('groupmode',v,'g-tab'+(v===groupMode?' selected':''),esc(t)+' <b>'+n+'</b>',t+' · '+n)).join('');
 const heading='<header class="cat-header"><div class="cat-heading"><h1>Жанры</h1><span class="cat-count" role="status">Показано '+groups.length+' из '+all.length+'</span></div>'+
  '<div class="gm-actions">'+tap('page','films','link','Весь каталог '+icon('arrow'),'Открыть все фильмы')+manageTools()+'</div></header>';
 const filters='<div class="g-tools"><div class="g-tabs">'+tabs+'</div>'+
  tap('groupsort','toggle','g-sort',icon('sort')+(groupSort==='size'?'По числу фильмов':'По алфавиту'),groupSort==='size'?'Сортировать по алфавиту':'Сортировать по числу фильмов')+'</div>';
 const empty='<div class="cat-empty panel">'+icon('genres')+'<h2>'+
  (!all.length?'Справочник пуст':q?'Жанр не найден':groupMode==='empty'?'В каждом жанре есть фильмы':'В выборке нет фильмов')+'</h2>'+
  (all.length?tap('groupreset','all','secondary','Показать все жанры','Сбросить поиск по жанрам'):'')+'</div>';
 return '<section id="genre-library" aria-label="Выберите жанр">'+heading+filters+
  (groups.length?'<div class="g-grid">'+groups.map(g=>genreTile(g,scoped)).join('')+'</div>':empty)+'</section>';
}
// Отчёт получает копию настроек каталога. В БД ничего не записывается.
let reportStart=null, numbersOnly=false;
function startReport(){
 reportStart={genre,query,order,facets:{...facets},savedOnly,showFilters};
 showFilters=false;
}
function endReport(keep=false){
 if(!reportStart)return;
 if(!keep){
  const s=reportStart;
  query=s.query; order=s.order; savedOnly=s.savedOnly;
  genre=state.genres.includes(s.genre)?s.genre:'';
  Object.assign(facets,s.facets);
 }
 showFilters=reportStart.showFilters;
 reportStart=null;
}
Object.assign(paths,{
 export:'M12 3v12m-5-5 5 5 5-5M4 15v5h16v-5',
 doc:'M5 3h9l5 5v13H5zM14 3v6h5M9 13h6m-6 4h4',
 ring:'M21 13a9 9 0 1 1-10-10v10zM15 3v6h6a8 8 0 0 0-6-6Z',
 star:'M12 2l3 6.5L22 10l-5 5 1 7-6-3.4L6 22l1-7-5-5 7-1.5Z',
 calendar:'M4 5h16v16H4zM8 3v4m8-4v4M4 10h16',
 globe:'M22 12a10 10 0 1 1-20 0 10 10 0 1 1 20 0M2 12h20M12 2q-9 10 0 20 9-10 0-20Z',
 people:'M16 21v-2a6 6 0 0 0-12 0v2M14 7a4 4 0 1 1-8 0 4 4 0 1 1 8 0M18 5q5 4 0 7m0 2q4 2 3 7',
 lens:'M22 12a10 10 0 1 1-20 0 10 10 0 1 1 20 0M5 5l5 9m-1-2 5-9m-2 5h9m-7 2 5 9m-4-7-5 9m2-5H3'
});
const tones=['#82dcd1','#a7aaff','#f9ac87','#8dd2ff','#ed95bf','#efd37d','#c4a2ff'];
const percent=(n,total)=>total?score({rating:100*n/total})+'%':'—';
const bySize=(a,b)=>b.n-a.n||alphabet.compare(a.name,b.name);
function analytics(list){
 const groups=new Map(), years=new Map(), ages=new Map(), places=new Map(), makers=new Map();
 const bins=Array(10).fill(0);
 let sum=0,rated=0,totalTime=0,timed=0;
 function item(map,label){
  const name=String(label??'').trim()||'Не указано';
  const key=name.toLocaleLowerCase('ru');
  if(!map.has(key))map.set(key,{name,n:0,sum:0,rated:0});
  return map.get(key);
 }
 for(const name of (genre?[genre]:state.genres))item(groups,name);
 for(const f of list){
  const g=item(groups,f.genre);
  g.n++;
  item(years,f.year||'').n++;
  item(ages,f.age).n++;
  item(makers,f.director).n++;
  const parts=countries(f);
  for(const p of new Set((parts.length?parts:['']).map(name=>item(places,name))))p.n++;
  if(Number(f.duration)>0){totalTime+=Number(f.duration);timed++}
  if(f.rating==null)continue;
  const r=Number(f.rating);
  if(!Number.isFinite(r)||r<0||r>10)continue;
  g.sum+=r;g.rated++;sum+=r;rated++;
  bins[Math.min(9,Math.floor(r))]++;
 }
 const ordered=map=>Array.from(map.values()).sort(bySize);
 const genres=ordered(groups);
 genres.forEach((g,i)=>{
  const art=genreArt.get(canon(g.name));
  g.color=art?'rgb('+art[1]+')':tones[i%tones.length];
  g.mean=g.rated?g.sum/g.rated:null;
 });
 const means=genres.filter(g=>g.rated).sort((a,b)=>b.mean-a.mean||bySize(a,b));
 return {n:list.length,sum,rated,totalTime,timed,genres,means,bins,ages:ordered(ages),
  years:Array.from(years.values()).sort((a,b)=>alphabet.compare(a.name,b.name)),
  places:ordered(places),makers:ordered(makers).slice(0,10)};
}
// Как System.Round в Delphi, ровно половину минуты округляем к чётному.
function averageTime(a){
 if(!a.timed)return '—';
 const m=a.totalTime/a.timed,whole=Math.floor(m);
 return minutes(m-whole===.5?whole+whole%2:Math.round(m));
}
function overview(a){
 const nGenres=a.genres.filter(g=>g.n).length;
 const items=[
  ['film','Фильмов',a.n,'Всего в базе · '+state.total],
  ['genres','Жанров в выборке',nGenres,'В справочнике · '+state.genres.length],
  ['star','Средний рейтинг',a.rated?score({rating:a.sum/a.rated}):'—','С оценкой · '+a.rated+' из '+a.n],
  ['clock','Средняя длительность',averageTime(a),'Всего · '+(minutes(a.totalTime)||'—')]
 ];
 return '<section class="overview" aria-label="Обзор каталога"><div class="stats">'+items.map(([id,t,v,h],i)=>
  '<div class="panel stat" style="--accent-k:'+tones[i]+'">'+icon(id)+'<span>'+t+'</span><b>'+esc(v)+'</b><small>'+h+'</small></div>').join('')+'</div></section>';
}
function chart(key,title,symbol,body,foot=''){
 const topic=({genres:'genres',shares:'genres',mean:'ratings',scores:'ratings',places:'audience',age:'audience',years:'credits',makers:'credits'})[key];
 if(reportTopic!=='all'&&reportTopic!==topic)return '';
 return '<section class="panel chart chart-'+key+'" aria-labelledby="ch-'+key+'"><h2 id="ch-'+key+'">'+icon(symbol)+title+'</h2>'+
 '<div class="plot">'+(body||'<p class="no-score">Нет фильмов с оценкой</p>')+'</div>'+(foot?'<p class="chart-note">'+foot+'</p>':'')+'</section>';
}
function columns(rows,heading='Фильмы'){
 if(!rows.length)return '';
 return '<div class="data-wrap"><table><thead><tr><th>Категория</th><th>'+heading+'</th></tr></thead><tbody>'+
 rows.map(([name,v])=>'<tr><th scope="row">'+esc(name)+'</th><td>'+esc(v)+'</td></tr>').join('')+'</tbody></table></div>';
}
function measures(groups,kind){
 const mean=kind==='mean', isGenre=kind==='genres'||mean;
 const val=g=>mean?score({rating:g.mean}):g.n;
 if(numbersOnly)return columns(groups.map(g=>[g.name,val(g)]),mean?'Среднее из 10':'Фильмы');
 if(!groups.length)return '';
 const max=mean?10:groups[0].n||1;
 return '<div class="measures">'+groups.map((g,i)=>{
  const width=100*(mean?g.mean:g.n)/max;
  const bar='<span class="measure" style="--ink:'+(g.color||tones[i%tones.length])+'">'+
   '<span class="measure-name">'+esc(g.name)+'</span><span class="rail"><i style="width:'+width+'%"></i></span><b>'+val(g)+'</b></span>';
  return isGenre&&state.genres.includes(g.name)?tap('drill',g.name,'measure-hit',bar,g.name+' · '+val(g)+' · '+(genre?'Все жанры':'Выбрать жанр')):bar;
 }).join('')+'</div>';
}
function shares(a){
 const parts=a.genres.filter(g=>g.n);
 if(numbersOnly)return columns(parts.map(g=>[g.name,percent(g.n,a.n)]),'Доля');
 let angle=0;
 const arcs=parts.map(g=>{
  const len=100*g.n/a.n;
  const gap=parts.length===1?0:Math.min(.6,len*.11);
  const svg='<circle pathLength="100" cx="60" cy="60" r="48" stroke="'+g.color+'" stroke-dasharray="'+(len-gap)+' '+(100-len+gap)+'" stroke-dashoffset="'+(-angle)+'"/>';
  angle+=len;return svg;
 });
 return '<div class="split-ring"><div class="ring-art" aria-hidden="true"><svg viewBox="0 0 120 120" fill="none" stroke-width="15">'+arcs.join('')+
 '</svg><div><b>'+a.n+'</b>'+filmCount(a.n).split(' ')[1]+'</div></div><div class="ring-key">'+parts.map(g=>
  '<div><i style="background:'+g.color+'"></i><span>'+esc(g.name)+'</span><b>'+percent(g.n,a.n)+'</b></div>').join('')+'</div></div>';
}
function ratingsPlot(a){
 if(!a.rated)return '';
 const ranges=a.bins.map((n,i)=>[i+'–'+(i+1),n]);
 if(numbersOnly)return columns(ranges);
 const max=Math.max(...a.bins);
 return '<div class="hist">'+ranges.map(([name,n],i)=>
  '<div class="bin"><div><i style="height:'+100*n/max+'%;--ink:'+ (i<5?'#e6a2be':i<7?'#fac486':'#83e4ca')+'"><b>'+n+'</b></i></div><small>'+name+'</small></div>').join('')+'</div>';
}
function yearPlot(a,list){
 if(numbersOnly)return columns(a.years.map(g=>[g.name,g.n]));
 if(a.years.length===1){
  const picks=list.slice().sort((x,y)=>(y.rating??-1)-(x.rating??-1)).slice(0,3);
  return '<div class="year-stage"><div><b>'+esc(a.years[0].name)+'</b><span>'+filmCount(a.n)+'</span></div><div class="reel">'+
   picks.map(f=>tap('detail',f.id,'year-film','<img alt="" src="'+pic(f)+'">',f.title)).join('')+'</div></div>';
 }
 const max=a.years.reduce((n,g)=>Math.max(n,g.n),1);
 return '<div class="year-scroll"><div class="year-bars">'+a.years.map(g=>
 '<div class="bin"><div><i style="height:'+100*g.n/max+'%;--ink:#97cafa"><b>'+g.n+'</b></i></div><small>'+esc(g.name)+'</small></div>').join('')+'</div></div>';
}
function agePlot(a){
 if(numbersOnly)return columns(a.ages.map(g=>[g.name,g.n]));
 return '<div class="age-track" aria-hidden="true">'+a.ages.map((g,i)=>'<i style="width:'+100*g.n/a.n+'%;background:'+tones[i%tones.length]+'"></i>').join('')+
 '</div><div class="age-list">'+a.ages.map((g,i)=>'<div><i style="background:'+tones[i%tones.length]+'"></i><b>'+esc(g.name)+'</b><span>'+filmCount(g.n)+'</span><strong>'+percent(g.n,a.n)+'</strong></div>').join('')+'</div>';
}
function makersPlot(a){
 if(numbersOnly)return columns(a.makers.map(g=>[g.name,g.n]));
 const top=a.makers[0].n;
 return '<ol class="makers">'+a.makers.map((g,i)=>'<li><span>'+String(i+1).padStart(2,'0')+'</span><b>'+esc(g.name)+'</b><div class="rail"><i style="width:'+100*g.n/top+'%"></i></div><strong>'+g.n+'</strong></li>').join('')+'</ol>';
}
let reportTopic='all';
const reportTopics=[['all','Все графики'],['genres','Жанры'],['ratings','Оценки'],['audience','Страны и возраст'],['credits','Годы и режиссёры']];
function plots(a,list){
 return '<div class="report-topics">'+reportTopics.map(([k,t])=>tap('topic',k,k===reportTopic?'chosen':'',k==='all'?'Все':t,t)).join('')+'</div><div class="analytics-grid">'+
 chart('genres','Фильмы по жанрам','graph',measures(a.genres,'genres'),numbersOnly?'':genre?'Нажми на жанр, чтобы вернуть все жанры.':'Нажми на жанр, чтобы пересчитать отчёт.')+
 chart('shares','Доля жанров','ring',shares(a))+
 chart('mean','Средний рейтинг по жанрам','star',measures(a.means,'mean'),a.rated?'По шкале от 0 до 10. Пустые оценки пропущены.':'')+
 chart('scores','Распределение оценок','graph',ratingsPlot(a),a.rated?'Например, 7–8 включает 7, но не 8. Оценка 10 входит в последний интервал.':'')+
 chart('places','Фильмы по странам','globe',measures(a.places,'country'),'Совместный фильм учитывается один раз в каждой стране.')+
 chart('age','Возрастные категории','people',agePlot(a))+
 chart('years','Фильмы по годам выпуска','calendar',yearPlot(a,list),a.years.length===1?'В выборке один год выпуска.':'')+
 chart('makers','Топ-10 режиссёров','lens',makersPlot(a),'При равном числе фильмов имена идут по алфавиту. Соавторы указаны вместе.')+'</div>';
}
function reports(){
 const list=filtered(), chips=chosenFilters();
 const outs=[['report','HTML-отчёт'],['csv','CSV'],['xlsx','Excel'],['txt','TXT']];
 const actions=outs.map(([v,t])=>tap('out',v,v==='report'?'primary':'secondary',(v==='report'?icon('doc'):'')+t,'Выгрузить фильмы · '+t)
   .replace('type="checkbox"',list.length?'type="checkbox"':'type="checkbox" disabled')).join('');
 const header='<header class="cat-header"><div class="cat-heading"><h1>Отчёты</h1><span class="cat-count" role="status">'+list.length+' из '+current().length+'</span></div>'+
  '<div class="r-export">'+icon('export')+actions+'</div></header>';
 const filterbar='<div class="panel cat-panel"><div class="cat-bar">'+
  catSelect('filter','Жанр',genre,[['','Все жанры'],...state.genres.map(g=>[g,g])])+
  tap('facets','toggle','cat-toggle'+(showFilters?' selected':''),icon('tune')+'Фильтры',showFilters?'Скрыть фильтры':'Показать фильтры')+
  tap('catalogfav','toggle','cat-toggle cat-like'+(savedOnly?' selected':''),icon('heart')+'<span>Избранное</span>','Только избранное')+
  '<div class="cat-switch">'+[['charts','graph','Графики'],['data','rows','Таблицы']].map(([k,id,text])=>tap('rview',k,'cat-mode'+((k==='data')===numbersOnly?' selected':''),icon(id)+'<span>'+text+'</span>',text)).join('')+'</div>'+
  tap('viewlist','1','link r-list','К фильмам '+icon('arrow'),'Открыть выборку в каталоге')+'</div>'+extraControls()+'</div>';
 const filters=chips.length?'<div class="cat-picks">'+chips.map(([key,title])=>tap('unpick',key,'cat-chip','<span>'+esc(title)+'</span>'+icon('cross'),'Убрать фильтр '+title)).join('')+
  tap('clear','all','link cat-reset','Сбросить всё','Очистить фильтры')+'</div>':'';
 const a=analytics(list);
 const empty='<div class="panel cat-empty">'+icon('graph')+'<h2>Нет фильмов для отчёта</h2><p>'+(chips.length?'Измени условия поиска или сбрось фильтры.':'В текущей выборке нет фильмов.')+'</p></div>';
 return '<section id="r-dash">'+header+filterbar+filters+overview(a)+(a.n?plots(a,list):empty)+'</section>';
}
// История экранов живёт в текущем сеансе WebView2.
const visits=[];
function rememberScreen(){
 visits.push({studio,page,y:window.scrollY,query,genre,order,savedOnly,showFilters,layout,
   facets:{...facets},reportStart,fromGenres,groupQuery,groupMode,groupSort,homeGenreFilter,
   rails:Array.from(document.querySelectorAll('.home-pick-cards,.home-row-cards'),r=>r.scrollLeft)});
 if(visits.length>40)visits.shift();
}
function previousScreen(){
 if(editor||genreDraft||$('#modal').open||savingPrefs)return;
 const last=visits.pop();
 if(!last){if(page!=='home')activate({page:'home'});return}
 if(page==='settings'){draftPrefs={...prefs};prefStyle(prefs);prefSearch='';prefMessage=''}
 if(page==='reports')endReport();
 ({studio,page,query,genre,order,savedOnly,showFilters,layout,reportStart,fromGenres,groupQuery,groupMode,groupSort,homeGenreFilter}=last);
 if(!state.genres.includes(genre))genre='';
 Object.assign(facets,last.facets);
 render();
 document.querySelectorAll('.home-pick-cards,.home-row-cards').forEach((r,i)=>r.scrollLeft=last.rails[i]||0);
 window.scrollTo(0,last.y);
}
// Общая шапка разделов. Родные элементы управления остаются в DOM.
function sectionHeader(){
 const header=$('#main .cat-header');
 if(!header)return;
 const heading=header.querySelector('.cat-heading');
 const back=$('#go-back');
 back.replaceChildren();
 back.insertAdjacentHTML('afterbegin',tap('goback',1,'return-btn',icon('prev'),'Назад (Alt + ←)'));
 header.prepend(back);
 const extra={sql:statements.length+' запросов',oop:'Объекты хранятся до закрытия программы',settings:'Оформление и поведение кинотеатра'};
 if(extra[page])heading.insertAdjacentHTML('beforeend','<span class="cat-count">'+esc(extra[page])+'</span>');
 const artwork=current().filter(f=>f.backdrop);
 if(!artwork.length)return;
 const offset={films:0,genres:3,reports:6,sql:9,oop:12,settings:15}[page]||0;
 const film=(genre&&['films','reports'].includes(page)&&artwork.find(f=>f.genre===genre))||artwork[offset%artwork.length];
 const image=new Image();
 image.onerror=()=>image.remove();
 image.alt='';image.className='section-art';image.src=film.backdrop;
 header.prepend(image);
}
function render(){
 resetBanner();
 const nav=$('#nav');
 if(['reports','sql','oop'].includes(page))studio=true;
 document.body.dataset.mode=studio?'studio':'viewer';
 const links=studio?pages.slice(1):[...pages.slice(0,3),['saved','Избранное']];
 const selected=page==='films'&&savedOnly&&!studio?'saved':page;
 const glyphs={home:'home',films:'film',genres:'tiles',saved:'heart',reports:'graph',sql:'db',oop:'code'};
 nav.innerHTML=links.map(([k,t])=>tap('page',k,selected===k?'active':'',icon(glyphs[k]),t)).join('');
 $('#mode').innerHTML=tap('page','switchMode','mode-btn',icon(studio?'execute':'tune'),studio?'Перейти к просмотру':'Управление каталогом');
 for(const item of document.querySelectorAll('.cinema-dock label[data-tap]')){
   item.dataset.tip=item.querySelector('input').getAttribute('aria-label')||item.title;
   item.removeAttribute('title');
 }
  $('#storage').textContent=studio?'Delphi VCL · Microsoft Access':'В избранном · '+current().filter(f=>f.fav).length;
  document.body.dataset.screen=page;
 const back=$('#go-back');
 back.replaceChildren();$('#side').append(back);
 const active=nav.querySelector('.active');
 if(active){
   active.querySelector('input').setAttribute('aria-current','page');
   const rect=active.getBoundingClientRect(),area=nav.getBoundingClientRect();
   if(rect.top<area.top||rect.bottom>area.bottom)nav.scrollTop+=rect.top-area.top;
 }

 const scope=page!=='settings'&&page!=='oop'&&page!=='sql'&&current().length!==state.total?`<div id="notice" class="panel"><span>Отбор в таблице · ${current().length} из ${state.total}</span><label data-tap class="link" data-cmd="reset"><input class="activation" type="checkbox" autocomplete="off">Показать все</label></div>`:'';
 $('#main').innerHTML=scope+({home,films:catalog,genres,reports,sql:sqlPage,oop:oopPage,settings:prefPage}[page])();
 sectionHeader();
 const search=$('#search'), onGenres=page==='genres';
 document.body.dataset.prefs=page==='settings'?'yes':'no';
 if(page==='settings'){
   search.placeholder='Поиск настроек';search.setAttribute('aria-label',search.placeholder);
   search.setAttribute('aria-description','По названию настройки');
   if(search.value!==prefSearch)search.value=prefSearch;
   return
 }
 if(page==='oop'){
   search.placeholder='Поиск в журнале';search.setAttribute('aria-label',search.placeholder);
   search.setAttribute('aria-description','По тексту результатов GetInfo');
   if(search.value!==lab.search)search.value=lab.search;
   return
 }
 if(page==='sql'){
   search.placeholder='Поиск запросов';search.setAttribute('aria-label',search.placeholder);
   search.setAttribute('aria-description','По номеру, названию или коду SQL');
   if(search.value!==sq.search)search.value=sq.search;
   return;
 }
 const term=onGenres?groupQuery:query;
 search.placeholder=onGenres?'Поиск по жанрам':page==='reports'?'Поиск в отчёте':'Поиск фильмов';
 search.setAttribute('aria-label',search.placeholder);
 search.setAttribute('aria-description',onGenres?'По названию жанра':'Название, режиссёр, жанр, страна или год');
 if(search.value!==term)search.value=term;
}
// Сохраняем цепочку открытых карточек отдельно от позиции в коллекции.
let trail=[];
function relatedFilms(f){
 if(!f.genre)return '';
 const list=current().filter(x=>x.id!==f.id&&x.genre===f.genre)
  .sort((a,b)=>(b.rating??-1)-(a.rating??-1)).slice(0,3);
 if(!list.length)return '';
 const tiles=list.map(x=>{
  const info=[x.year,minutes(x.duration)].filter(Boolean).map(esc).join(' · ');
  const rank=x.rating==null?'':'<span class="star">★ '+score(x)+'</span>';
  return tap('related',x.id,'suggestion',
   '<img alt="" loading="lazy" src="'+pic(x)+'"><span class="suggestion-copy"><b>'+esc(x.title)+'</b><small>'+info+'</small>'+rank+'</span>',x.title);
 }).join('');
 return '<section class="more-movies"><div class="head"><h3>Ещё в жанре «'+esc(f.genre)+'»</h3>'+
  tap('genre',f.genre,'link','Все '+icon('arrow'),'Все фильмы жанра «'+f.genre+'»')+'</div>'+
  '<div class="suggestions">'+tiles+'</div></section>';
}
let playing=null;
function stopClip(){
 if(!playing)return;
 const old=playing;playing=null;
 const v=old.v;
 if(v){v.onerror=null;v.pause();v.removeAttribute('src');v.load()}
 if(old.frame)old.frame.remove();
 if(old.full&&document.fullscreenElement)document.exitFullscreen().catch(()=>{});
}
function clipLink(f){
 const id=f.trailerYouTubeID;
 return /^[A-Za-z0-9_-]{11}$/.test(id||'')?'https://www.youtube.com/watch?v='+id:'';
}
function trailer(f){
 const local=f.clipURL,yt=clipLink(f),available=!!(local||yt);
 const label=local?(demoEditor&&local.startsWith('data:')?'Демо · 6 секунд':'MP4'):yt?'YouTube':'';
 const play=tap('playclip',f.id,'tr-start',icon('execute')+'Смотреть трейлер','Смотреть трейлер');
 const add=tap('edit',f.id,'secondary',icon('plus')+'Добавить трейлер','Добавить трейлер');
 return '<section id="trailer"><header><h3>Трейлер</h3><small>'+label+'</small></header>'+
 '<div id="tr-stage" class="'+(available?'tr-cover':'tr-empty')+'"><img class="tr-bg" alt="" src="'+esc(f.backdrop||pic(f))+'">'+
 (available?play:'<div><p>'+((f.videoFile||f.videoURL)?'Источник недоступен':'Трейлер пока не добавлен')+'</p>'+add+'</div>')+'</div>'+
 '<div class="tr-bottom"><span role="status" id="tr-status">'+(f.videoFile&&!local?'Локальный файл недоступен':'')+'</span>'+
 (yt?(local&&f.youtubeFrame?tap('ytclip',f.id,'link','Версия YouTube','Смотреть через YouTube'):'')+tap('watchyt',f.id,'link','Открыть на YouTube ↗','Открыть в браузере'):'')+'</div></section>';
}
function clipTime(t){
 t=Math.max(0,Math.floor(t||0));return Math.floor(t/60)+':'+String(t%60).padStart(2,'0')
}
function playClip(f,online=false){
 if(!f)return;
 stopClip();
 const stage=$('#tr-stage'),note=$('#tr-status');
 if(!stage)return;
 stage.scrollIntoView({block:'center'});
 stage.className='tr-live';note.textContent='';
 if(online||!f.clipURL){
  if(!f.youtubeFrame){stage.innerHTML='<p>Открой трейлер на YouTube по ссылке ниже.</p>';return}
  stage.innerHTML='<iframe title="Трейлер YouTube" allow="autoplay; encrypted-media; fullscreen" allowfullscreen src="'+esc(f.youtubeFrame)+'"></iframe>';
  playing={frame:stage.querySelector('iframe')};return;
 }
 stage.innerHTML='<video id="tr-video" playsinline preload="metadata"></video>'+
 '<div id="tr-tools">'+tap('trctrl','play','tr-btn','▶','Воспроизведение или пауза')+
 '<span id="tr-time">0:00</span><input type="range" min="0" max="1000" value="0" id="tr-seek" aria-label="Перемотка">'+
 '<span id="tr-total">0:00</span>'+tap('trctrl','mute','tr-btn','♪','Звук')+
 '<input id="tr-vol" type="range" min="0" max="100" value="85" aria-label="Громкость">'+tap('trctrl','full','tr-btn','⛶','На весь экран')+'</div>';
 const v=$('#tr-video'),seek=$('#tr-seek'),vol=$('#tr-vol');
 const p=playing={v,stage,seek,vol,last:0,volume:85,full:false};v.volume=.85;
 v.onerror=()=>{if(playing!==p)return;if(clipLink(f)){playClip(f,true);note.textContent='MP4 недоступен. Выбран YouTube.'}else{stopClip();stage.innerHTML='<p>Не удалось открыть MP4. Проверь файл и кодеки.</p>'}};
 v.onplaying=()=>{if(playing===p)note.textContent=''};
 v.onclick=()=>clipControl('play');
 v.ondblclick=()=>clipControl('full');
 v.src=f.clipURL;
 v.play().catch(()=>{if(playing===p)note.textContent='Нажми ▶ для запуска.'});
}
function clipControl(key){
 const p=playing;if(!p||!p.v)return;
 const v=p.v;
 if(key==='play'){
  if(v.paused)v.play().catch(()=>{});else v.pause()
 }else if(key==='mute')v.muted=!v.muted;
 else if(key==='full'){
  if(document.fullscreenElement)document.exitFullscreen().catch(()=>{});
  else {p.full=true;if(p.stage.classList.contains('tr-wide')||!p.stage.requestFullscreen)p.stage.classList.toggle('tr-wide');else p.stage.requestFullscreen().catch(()=>{p.stage.classList.toggle('tr-wide')})}
 }
 clipTick();
}
function clipTick(){
 const p=playing;
 if(!p)return;
 if(!$('#modal').open){stopClip();return}
 if(!p.v)return;
 const v=p.v;
 if(!v.isConnected){stopClip();return}
 if(+p.vol.value!==p.volume){p.volume=+p.vol.value;v.volume=p.volume/100;v.muted=false}
 if(isFinite(v.duration)&&v.duration>0){
  if(+p.seek.value!==p.last)v.currentTime=v.duration*(+p.seek.value)/1000;
  p.last=Math.round(v.currentTime/v.duration*1000);p.seek.value=String(p.last);
  $('#tr-total').textContent=clipTime(v.duration);
 }
 $('#tr-time').textContent=clipTime(v.currentTime);
 const play=$('[data-trctrl="play"]'),mute=$('[data-trctrl="mute"]');
 if(play)play.lastChild.nodeValue=v.paused?'▶':'Ⅱ';
 if(mute)mute.lastChild.nodeValue=v.muted||!v.volume?'×':'♪';
}
function watchYT(f){
 if(!f||!clipLink(f))return;
 if(playing?.v)playing.v.pause();
 if(playing?.frame){stopClip();detail(f,'back')}
 if(demoEditor)window.open(clipLink(f),'_blank','noopener,noreferrer');else send('watchYT',f.trailerYouTubeID);
}
document.addEventListener('visibilitychange',()=>{
 if(document.hidden)resetBanner();
 if(document.hidden&&playing){const f=lookup(trail[trail.length-1]);stopClip();if(f&&$('#modal').open)detail(f,'back')}
});
$('#modal').addEventListener('close',()=>{if(!$('#modal').open){stopClip();if(heroNode?.classList.contains('fd-art'))resetBanner()}});

let pendingHeart=0;
function heartControl(f){
 const title=f.fav?'Убрать из избранного':'Добавить в избранное';
 return tap('fdheart',f.id,'fd-icon fd-heart'+(f.fav?' liked':''),icon('heart'),title);
}
function changeHeart(id){
 const f=lookup(id),slot=$('#fd-love');
 if(!f||!slot||pendingHeart||pendingCommand)return;
 if(!state.canEdit){beginEdit(f);return}
 const data={id:f.id,fav:!f.fav,photo:'keep',token:'',videoMode:'keep',videoToken:'',videoURL:f.videoURL||'',videoURLChanged:false};
 for(const k of editKeys)data[k]=k==='rating'?'keep':String(f[k]??'');
 const payload=JSON.stringify(data);
 if(JSON.stringify({session,action:'saveFilm',value:payload}).length>65000){beginEdit(f);return}
 pendingHeart=f.id;
 slot.innerHTML='<span class="fd-icon" role="status">…</span>';
 send('saveFilm',payload);
}
function finishHeart(message=''){
 const id=pendingHeart;pendingHeart=0;
 const slot=$('#fd-love'),f=lookup(id);
 if(!slot||!f||Number(slot.closest('.fd').dataset.movie)!==id)return;
 slot.innerHTML=heartControl(f);
 const note=$('#fd-note');
 if(note)note.textContent=message;
}
function detail(f,navigation='new'){
 resetBanner();
 stopClip();
 if(!f)return;
 const d=$('#modal');
 if(navigation==='new'||!d.open)trail=[];
 if(navigation!=='back'){
   if(trail.length>=32)trail.shift();
   trail.push(f.id);
 }
 const description=String(f.description||'').trim()||'Описание пока не добавлено.';
 const related=relatedFilms(f);
 const tabs=[['about','О фильме'],['video','Трейлер'],...(related?[['more','Похожие']]:[]),['art','Постер']];
 const available=f.clipURL||clipLink(f);
 const returnTitle=trail.length>1?'Предыдущий фильм':'Вернуться к списку фильмов';
 const logo=tap(trail.length>1?'back':'close',1,'film-logo',$('.wrap .logo').outerHTML,returnTitle);
 const goBack=tap(trail.length>1?'back':'close',1,'fd-icon film-return',icon('prev'),returnTitle);
 const genreLink=f.genre?tap('genre',f.genre,'fd-genre',esc(f.genre)+icon('arrow'),'Все фильмы жанра «'+f.genre+'»'):'';
 const facts=[['Год выхода',esc(f.year||'')],['Режиссёр',esc(f.director||'')],['Страна',esc(f.country||'')],['Жанр',genreLink]]
  .filter(([,v])=>v).map(([key,v])=>'<div><dt>'+key+'</dt><dd>'+v+'</dd></div>').join('');
 const tags=[minutes(f.duration),f.age,f.format].filter(Boolean).map(esc).join(' &nbsp;·&nbsp; ');
 const rating=f.rating==null?'':'<b>★ '+score(f)+'</b>';
 const action=available?tap('fdtab','video','fd-preview','<img src="'+esc(f.backdrop||pic(f))+'" alt=""><span>'+icon('execute')+'</span><b>Смотреть трейлер</b>','Смотреть трейлер'):
 tap('edit',f.id,'fd-preview','<img src="'+esc(f.backdrop||pic(f))+'" alt=""><span>'+icon('plus')+'</span><b>Добавить трейлер</b>','Добавить трейлер');
 const previewButton=prefs.preview==='on'&&(f.clipURL||f.youtubeFrame)?
  tap('fdpause',1,'fd-icon fd-pause','<span aria-hidden="true">Ⅱ</span>','Остановить фоновый трейлер'):'';
 d.innerHTML='<article class="fd" data-movie="'+Number(f.id)+'" data-tab="about" aria-labelledby="movie-name">'+
 stageArt(f,'fd-art')+'<div class="fd-tint"></div>'+
 '<header class="film-bar"><div class="film-start">'+logo+goBack+'</div><nav class="fd-nav" aria-label="Разделы фильма">'+tabs.map(([k,t])=>tap('fdtab',k,'fd-tab'+(k==='about'?' current':''),t,t)).join('')+'</nav>'+
 '<div class="fd-tools">'+previewButton+tap('edit',f.id,'fd-icon',icon('edit'),'Редактировать фильм')+
 tap('del',f.id,'fd-icon fd-delete',icon('trash'),'Удалить фильм')+'</div></header>'+
 '<main class="fd-main"><section class="fd-copy"><h2 id="movie-name" class="'+(String(f.title).length>24?'fd-long':'')+'">'+esc(f.title)+'</h2>'+
 '<div class="fd-meta">'+rating+'<span>'+tags+'</span>'+'</div><p id="fd-text">'+esc(description)+'</p><div class="film-actions">'+tap('fdexpand',1,'fd-expand secondary','Читать полностью '+icon('down'),'Читать полностью')+'<div id="fd-love">'+heartControl(f)+'</div></div><div id="fd-note" role="status"></div></section>'+
 '</main>'+
 '<aside class="fd-aside"><dl>'+facts+'</dl>'+action+'</aside><section class="fd-panel" hidden></section></article>';
 const root=d.querySelector('.fd'),panel=root.querySelector('.fd-panel');
 root.querySelector('.film-logo').title=returnTitle;
 root.querySelector('.film-return').title=returnTitle;
 const frameHost=document.createElement('div');
 frameHost.className='fd-frame';
 frameHost.setAttribute('aria-hidden','true');
 root.querySelector('.fd-art').appendChild(frameHost);
 function measure(){
  const t=root.querySelector('#fd-text');
  if(root.dataset.tab==='about'&&!root.classList.contains('expanded'))root.querySelector('.fd-expand').hidden=t.scrollHeight<=t.clientHeight+1;
 }
 root.changeView=key=>{
  if(!tabs.some(([k])=>k===key)||root.dataset.tab===key)return;
  resetBanner();stopClip();
  root.dataset.tab=key;
  root.querySelectorAll('.fd-tab').forEach(el=>el.classList.toggle('current',el.dataset.fdtab===key));
  panel.hidden=key==='about';
  panel.innerHTML=key==='video'?trailer(f):key==='more'?related:key==='art'?'<img class="fd-full" data-film-art="'+Number(f.id)+'" src="'+esc(f.posterFull||pic(f))+'" alt="'+esc(f.title)+'">':'';
  d.scrollTop=0;
  measure();
  if(key==='video'&&available)playClip(f);
 };
 if(!d.open)d.showModal();
 d.scrollTop=0;
 measure();
 if(typeof ResizeObserver!=='undefined'){
  const observer=new ResizeObserver(measure);
  observer.observe(root.querySelector('#fd-text'));
  const cleanup=new MutationObserver(()=>{if(!root.isConnected){observer.disconnect();cleanup.disconnect()}});
  cleanup.observe(d,{childList:true});
 }
}
function showData(data){
 if(playing)stopClip();
 const old=current()[heroIndex]?.id;
 state=data;images.clear();
 for(const f of current())if(f.poster)images.set(f.id,f.poster);
 const chosen=old??current().slice().sort((a,b)=>b.year-a.year||b.rating-a.rating)[0]?.id;
 heroIndex=Math.max(0,current().findIndex(f=>f.id===chosen));
 if(!state.genres.includes(genre))genre='';
 $('#storage').textContent='Delphi VCL · Microsoft Access';
 render();
}
// В редакторе меняется только черновик. До сохранения каталог не затрагиваем.
let editor=null;
const demoEditor=false;
const editKeys=['title','director','genre','year','duration','rating','age','format','country','description'];
const control=key=>document.getElementById('ef-'+key);
Object.assign(paths,{
 upload:'M12 16V3m-5 5 5-5 5 5M4 14v6h16v-6',
 photo:'M3 4h18v16H3zM3 17l6-6 4 4 3-3 5 5M17 8a1 1 0 1 1-2 0 1 1 0 1 1 2 0',
 ok:'M4 12l5 5L20 6',
 undo:'M9 5 3 11l6 6M3 11h12a6 6 0 0 1 6 6'
});
function editField(key,name,placeholder,value,attrs='',size=2){
 return '<label class="ef-field ef-'+key+' ef-w'+size+'"><span>'+name+'</span><input autocomplete="off" id="ef-'+key+'" value="'+esc(value)+'" placeholder="'+esc(placeholder)+'" '+attrs+'></label>';
}
function editSelect(key,name,empty,items,value,size=2){
 const list=Array.from(new Set(items));
 if(value&&!list.includes(value))list.push(value);
 return '<label class="ef-field ef-'+key+' ef-w'+size+'"><span>'+name+'</span><select id="ef-'+key+'"><option value="">'+empty+'</option>'+
 list.map(v=>'<option value="'+esc(v)+'"'+(v===value?' selected':'')+'>'+esc(v)+'</option>').join('')+'</select>'+icon('down')+'</label>';
}
function drawPoster(){
 const e=editor;
 const has=e.photo==='replace'||(e.photo==='keep'&&(e.film.hasPhoto||e.film.poster));
 const src=e.photo==='replace'?e.picture:e.photo==='keep'?e.film.poster:'';
 const empty='<div class="ef-empty">'+icon('photo')+'<b>'+(has?'Файл недоступен':'Постер фильма')+'</b><small>JPG, PNG · до 20 МБ</small></div>';
 const picker=demoEditor?'<label class="ef-pick">'+icon('upload')+(has?'Заменить постер':'Выбрать постер')+'<input id="ef-file" type="file" accept="image/jpeg,image/png"></label>':
  tap('pick','1','ef-pick',icon('upload')+(has?'Заменить постер':'Выбрать постер'),'Выбрать постер');
 control('art').innerHTML='<div class="ef-sheet">'+(src?'<img alt="Постер" src="'+esc(src)+'">':empty)+'</div>'+
  '<div class="ef-poster-buttons">'+picker+(has?tap('uncover','1','ef-remove',icon('trash'),'Убрать постер'):'')+'</div>'+
  (e.photo!=='keep'?tap('undoart','1','link ef-undo',icon('undo')+'Вернуть исходный','Отменить изменение постера'):'');
 control('glow').innerHTML=src?'<img alt="" src="'+esc(src)+'">':'';
 if(demoEditor)control('file').onchange=previewImage;
}
function videoTools(){
 const e=editor, box=control('video');
 const file=e.videoMode==='replace'?e.videoName:e.videoMode==='remove'?'':e.film.videoFile||'';
 const message=e.videoMode==='replace'?'Скопируется при сохранении':file&&e.film.trailerSource!=='local'?'Файл не найден':file?'Локальный файл':'MP4 не выбран';
 const pick=demoEditor?'<label class="vid-pick">'+icon('upload')+'Выбрать MP4<input id="vid-file" type="file" accept=".mp4,video/mp4"></label>':tap('videopick',1,'vid-pick',icon('upload')+(file?'Заменить MP4':'Выбрать MP4'),'Выбрать MP4');
 box.innerHTML='<div class="vid-label"><strong>'+esc(file||message)+'</strong>'+(file?'<small>'+message+'</small>':'')+'</div><div class="vid-buttons">'+pick+
 (file?tap('videoremove',1,'vid-remove','Отвязать','Убрать привязку без удаления файла'):'')+
 (e.videoMode!=='keep'?tap('videoundo',1,'vid-pick','Вернуть','Вернуть исходный файл'):'')+'</div>';
 if(demoEditor)$('#vid-file').onchange=()=>{
  const f=$('#vid-file').files[0];if(!f)return;
  if(!/\.mp4$/i.test(f.name)||!f.size)return editorProblem('Выбери непустой MP4.');
  editorReply({kind:'video',detail:f.name,token:'demo'});
 };
}

function beginEdit(film=null,preset=''){
 stopClip();
 if(editor||pendingCommand)return;
 if(!state.canEdit){
   if(film)$('#modal').close();
   send(film?'edit':preset?'addInGenre':'add',film?film.id:preset);
   return;
 }
 const f=film||{id:0,genre:preset,format:'2D'};
 const d=$('#modal');
 editor={film:f,videoMode:'keep',videoToken:'',videoName:'',photo:'keep',token:'',picture:'',busy:false,initial:null,confirm:false};
 const info=film?'№ '+f.id+(f.created?' · Добавлен '+esc(f.created):''):'Добавление в каталог';
 const title=film?'Редактирование фильма':'Новый фильм';
 const scoreText=f.rating==null?'':score(f);
 const fields=editField('title','Название фильма *','Введите название',f.title,'maxlength="150" required',6)+
  editField('director','Режиссёр *','Имя и фамилия',f.director,'maxlength="120" required',3)+
  editSelect('genre','Жанр *','Выберите жанр',state.genres,f.genre,3)+
  editField('year','Год выпуска *','2026',f.year,'inputmode="numeric" maxlength="4" required')+
  editField('duration','Длительность, мин *','120',f.duration,'inputmode="numeric" required')+
  editField('rating','Рейтинг','0 – 10',scoreText,'inputmode="decimal"')+
  editField('country','Страна','Например, США',f.country,'',3)+
  editSelect('format','Формат','—',['2D','3D'],f.format,1)+
  editField('age','Возраст','12+',f.age,'')+
  '<label class="ef-field ef-w6"><span>Описание</span><textarea id="ef-description" placeholder="О чём этот фильм?"></textarea></label>';
 d.innerHTML='<article class="ef" data-pane="info" aria-labelledby="movie-name"><div id="ef-glow" aria-hidden="true"></div>'+
  '<header class="ef-header"><div><h2 id="movie-name">'+title+'</h2><small>'+info+(demoEditor?' · Демо без записи в Access':'')+'</small></div>'+
  '<nav class="edit-tabs" aria-label="Разделы редактора">'+tap('epane','info','',icon('film')+'Данные фильма','Данные фильма')+tap('epane','video','',icon('execute')+'Трейлер','Трейлер')+'</nav>'+
  tap('cancelcard','1','ef-x',icon('cross'),'Закрыть редактор')+'</header>'+
  '<div class="ef-content"><aside><div id="ef-art"></div>'+
  '<label class="ef-love"><input id="ef-fav" type="checkbox" aria-label="В избранном" '+(f.fav?'checked':'')+'>'+icon('heart')+'<span class="ef-off">В избранное</span><span class="ef-on">В избранном</span></label></aside>'+
  '<div class="edit-pages"><div class="ef-fields">'+fields+'</div>'+
  '<section class="vid"><h3>Трейлер</h3><p>Если выбраны оба источника, первым воспроизводится MP4. При отвязке файл останется на диске.</p>'+
  '<label class="ef-field"><span>Ссылка YouTube</span><input id="ef-videourl" type="text" maxlength="2048" placeholder="https://youtu.be/…" autocomplete="off"></label><div id="ef-video"></div></section></div></div>'+
  '<footer class="ef-foot"><div id="ef-message" role="alert"></div><div id="ef-buttons"></div></footer></article>';
 // Присваивание value не позволяет тексту описания менять HTML.
 control('description').value=f.description||'';
 drawPoster();
 control('videourl').value=f.videoURL||'';videoTools();
 editor.initial=readDraft();
 editorFooter();
 if(!d.open)d.showModal();
 d.scrollTop=0;
 control('title').focus({preventScroll:true});
}
function readDraft(){
 const data={id:editor.film.id};
 for(const k of editKeys)data[k]=control(k).value;
 data.fav=control('fav').checked;
 data.videoMode=editor.videoMode;data.videoToken=editor.videoToken;
 data.videoURL=control('videourl').value.trim();data.videoURLChanged=data.videoURL!==(editor.film.videoURL||'').trim();
 data.photo=editor.photo;data.token=editor.token;
 return data;
}
function editorFooter(message='',bad=false){
 const e=editor;
 const note=control('message');
 note.textContent=message||(e.confirm?'Закрыть без сохранения?':'* Обязательные поля');
 note.className=bad?'ef-error':'';
 control('buttons').innerHTML=e.busy?'<span class="ef-wait">Подождите…</span>':e.confirm?
  tap('continuecard','1','secondary','Продолжить','Продолжить редактирование')+
  tap('discardcard','1','danger','Не сохранять','Закрыть без сохранения'):
  tap('cancelcard','1','secondary','Отмена','Отмена')+tap('savecard','1','primary',icon('ok')+(e.film.id?'Сохранить':'Добавить фильм'),'Сохранить фильм');
}
function lockCard(busy,reason=''){
 editor.busy=busy;
 for(const el of $('#modal').querySelectorAll('input,select,textarea'))el.disabled=busy;
 editorFooter(reason);
}
function closeDraft(saved=false){
 const e=editor;
 editor=null;
 const d=$('#modal');
 if(!saved&&!demoEditor){if(e.token)send('clearPicked');else if(e.videoToken)send('clearVideo')}
 if(!saved&&e.film.id&&lookup(e.film.id)){
   detail(lookup(e.film.id),'back');
 }else{
   d.close();d.innerHTML='';
 }
}
function editPane(name){
 const form=$('#modal .ef');
 form.dataset.pane=name==='video'?'video':'info';
 form.querySelector('.ef-content').scrollTop=0;
}
function editorProblem(message,key){
 if(key){
  editPane(key==='videourl'?'video':'info');
  const field=control(key);
  field.setAttribute('aria-invalid','true');
  field.focus();field.scrollIntoView({block:'nearest'});
 }
 editorFooter(message,true);
}
function commitDraft(){
 const e=editor;
 if(!e||e.confirm||e.busy||pendingCommand)return;
 for(const k of editKeys)control(k).removeAttribute('aria-invalid');
 const v=readDraft();
 for(const k of editKeys)if(k!=='description')v[k]=v[k].trim();
 if(!v.title)return editorProblem('Введи название фильма.','title');
 if(!v.director)return editorProblem('Укажи режиссёра.','director');
 if(!state.genres.includes(v.genre))return editorProblem('Выбери жанр из справочника.','genre');
 const maxYear=new Date().getFullYear()+1;
 if(!/^\d{4}$/.test(v.year)||+v.year<1888||+v.year>maxYear)return editorProblem('Год выпуска от 1888 до '+maxYear+'.','year');
 if(!/^\d+$/.test(v.duration)||+v.duration<1||+v.duration>2147483647)return editorProblem('Укажи целое число минут больше нуля.','duration');
 if(v.rating&&(!/^\d{1,2}([.,]\d+)?$/.test(v.rating)||Number(v.rating.replace(',','.'))>10))return editorProblem('Рейтинг от 0 до 10 или пустое поле.','rating');
 if(v.format&&!['2D','3D'].includes(v.format))return editorProblem('Выбери 2D или 3D.','format');
 if(v.videoURLChanged&&v.videoURL&&!/^https?:\/\/(?:(?:www\.)?youtu\.be\/|(?:(?:www|m|music)\.)?youtube\.com\/(?:watch\?(?:[^&#\s]*&)*v=|embed\/|shorts\/|live\/)|(?:www\.)?youtube-nocookie\.com\/embed\/)[a-z0-9_-]{11}(?:[?&#][^\s]*)?$/i.test(v.videoURL))
   return editorProblem('Проверь ссылку на видео YouTube.','videourl');
 if(e.film.videoEnabled===false&&(v.videoMode!=='keep'||v.videoURLChanged))return editorProblem('В таблице Films нужны поля trailer_url и trailer_file.');
 if(demoEditor){v.videoFile=e.videoMode==='replace'?e.videoName:e.videoMode==='remove'?'':e.film.videoFile||'';v.trailerSource=v.videoFile?'local':v.videoURL?'youtube':'none';savePreview(v);return}
 if(v.id&&v.rating===e.initial.rating)v.rating='keep';
 const payload=JSON.stringify(v);
 if(JSON.stringify({session,action:'saveFilm',value:payload}).length>65000)
  return editorProblem('Описание слишком длинное для редактора. Сократи текст или используй табличный режим.','description');
 lockCard(true,'Сохранение фильма…');
 send('saveFilm',payload);
}
function cardAction(d){
 const e=editor;
 if(!e||e.busy)return;
 if(d.continuecard||d.cancelcard&&e.confirm){e.confirm=false;editorFooter();return}
 if(d.discardcard&&e.confirm){closeDraft();return}
 if(d.cancelcard){
   if(JSON.stringify(e.initial)===JSON.stringify(readDraft()))closeDraft();
   else{e.confirm=true;editorFooter()}
   return;
 }
 if(e.confirm)return;
 if(d.epane){editPane(d.epane);return}
 if(d.videopick&&!pendingCommand){lockCard(true,'Выбор MP4…');send('pickVideo');return}
 if(d.videoremove||d.videoundo){
   if(e.videoToken&&!demoEditor)send('clearVideo');
   e.videoToken='';e.videoName='';e.videoMode=d.videoundo||!e.film.videoFile?'keep':'remove';videoTools();editorFooter();return
 }
 if(d.savecard)commitDraft();
 else if(d.pick&&!pendingCommand){lockCard(true,'Выбор постера…');send('pickPoster')}
 else if(d.uncover||d.undoart){
   if(e.token&&!demoEditor)send('clearPicked');
   e.photo=d.undoart||(!e.film.hasPhoto&&!e.film.poster)?'keep':'remove';
   e.token='';e.picture='';drawPoster();editorFooter();
 }
}
function editorReply(m){
 if(!editor)return;
 lockCard(false);
 if(m.kind==='video'){editor.videoMode='replace';editor.videoToken=m.token;editor.videoName=m.detail;videoTools();return}
 if(m.kind==='poster'){
  editor.photo='replace';editor.token=m.token;editor.picture=m.detail;drawPoster();
 }else if(m.kind==='error')editorProblem(m.detail||'Не удалось выполнить операцию.');
}
function afterCommit(id){
 closeDraft(true);
 const f=lookup(id);
 if(f)detail(f);
 else notify('Фильм сохранён. Он не входит в текущую выборку.');
}

// Плитка считает фильмы текущей выборки. Карточка жанра показывает
// количество во всей базе, включая записи за пределами фильтра.
let genreDraft=null;
paths.refresh='M20 11a8 8 0 1 0-2 6M20 4v7h-7';
function manageTools(){
 if(!Array.isArray(state.genreInfo))return '';
 return tap('syncgenres','1','gm-sync',icon('refresh'),'Обновить справочник жанров')+
  tap('newgenre','1','primary gm-add',icon('plus')+'Новый жанр','Добавить жанр');
}
function genrePencil(name){
 if(!Array.isArray(state.genreInfo))return '';
 return tap('managegenre',name,'gm-pencil',icon('edit'),'Изменить жанр «'+name+'»');
}
function openGenreForm(name=''){
 if(!Array.isArray(state.genreInfo)||genreDraft||editor||pendingCommand)return;
 const record=name?state.genreInfo.find(x=>x.name===name):null;
 if(name&&!record){notify('Обнови справочник жанров.');return}
 genreDraft={id:record?.id||0,old:name,count:record?.count||0,mode:'edit',text:name,busy:false};
 genreDialog();
}
function genreDialog(){
 const g=genreDraft,m=$('#modal');
 const remove=g.mode==='remove';
 const [symbol,rgb]=genreArt.get(canon(g.old))||['genres','152,212,247'];
 const title=remove?'Удалить жанр?':g.id?'Изменить жанр':'Новый жанр';
 const action=remove?'Удалить':g.id?'Сохранить':'Добавить жанр';
 const films=current().filter(f=>f.genre===g.old).sort((a,b)=>(b.rating??-1)-(a.rating??-1)).slice(0,3);
 const covers=films.map(f=>'<img alt="" src="'+esc(pic(f))+'">').join('');
 const hint=remove?'В базе нет фильмов этого жанра. Восстановить запись после удаления нельзя.':
  !g.id?'После создания жанр появится в справочнике и в карточках фильмов.':
  g.count?'После переименования фильмы сохранят связь с жанром. Для удаления сначала перенеси их в другой жанр.':'Этот жанр можно переименовать или удалить.';
 const form=remove?'':'<div class="gm-field"><label for="gm-name">Название жанра</label><small id="gm-length"></small></div>'+
  '<input type="text" id="gm-name" placeholder="Например, детектив" value="'+esc(g.text)+'" autocomplete="off" aria-describedby="gm-error">';
 const canDelete=g.id&&!remove&&!g.count;
 m.classList.add('gm-modal');
 m.innerHTML='<article class="gm-card" style="--tint:'+rgb+'">'+
  '<header><h2 id="movie-name">'+title+'</h2>'+tap('gmclose','1','gm-close',icon('cross'),'Закрыть')+'</header>'+
  '<div class="gm-sample"><div class="genre-orbit" aria-hidden="true"></div><span class="g-icon">'+icon(remove?'trash':symbol)+'</span><div class="gm-copy">'+
  '<small class="sample-caption">В каталоге</small><strong id="gm-preview">'+esc(g.old||'Новый жанр')+'</strong><small>'+filmCount(g.count)+(g.id?' в базе':'')+'</small></div>'+
  (covers?'<div class="gm-fan">'+covers+'</div>':'')+'</div>'+
  form+'<p class="gm-hint">'+hint+'</p><div id="gm-error" role="alert"></div>'+
  '<footer>'+(canDelete?tap('gmremove','1','gm-trash',icon('trash')+'Удалить','Удалить пустой жанр'):'')+
  tap('gmclose','1','secondary',remove?'Назад':'Отмена',remove?'Вернуться к редактированию':'Отмена')+
  tap('gmapply','1',remove?'danger':'primary',icon(remove?'trash':'ok')+action,action)+'</footer></article>';
 if(!m.open)m.showModal();
 m.scrollTop=0;
 if(!remove){
   const field=$('#gm-name');
   genreInput();field.focus();field.select();
 }else m.querySelector('[data-gmclose].secondary input')?.focus();
}
function genreInput(){
 const g=genreDraft;
 if(!g||g.busy||g.mode==='remove')return;
 const field=$('#gm-name');
 const value=field.value;
 if(g.last===value)return;
 g.last=value;
 g.text=value;
 const clean=value.trim();
 $('#gm-preview').textContent=clean.slice(0,60)||'Новый жанр';
 const [glyph,tint]=genreArt.get(canon(clean))||['genres','133,220,199'];
 $('#modal .gm-card').style.setProperty('--tint',tint);
 $('#modal .gm-sample .g-icon').innerHTML=icon(glyph);
 $('#gm-length').textContent=clean.length+' / 60';
 $('#gm-error').textContent=clean.length>60?'Название длиннее 60 символов.':'';
 field.removeAttribute('aria-invalid');
}
function quitGenre(){
 genreDraft=null;
 const m=$('#modal');
 m.close();m.classList.remove('gm-modal');m.innerHTML='';
}
function genreError(message){
 if(!genreDraft)return;
 genreDraft.busy=false;
 const m=$('#modal');
 for(const el of m.querySelectorAll('input'))el.disabled=false;
 $('#gm-error').textContent=message;
 if(genreDraft.mode==='edit'){
   const field=$('#gm-name');field.setAttribute('aria-invalid','true');field.focus();
 }
}
function genreAction(d){
 const g=genreDraft;
 if(!g||g.busy||pendingCommand)return;
 if(d.gmclose){
   if(g.mode==='remove'){g.mode='edit';g.last=null;genreDialog()}
   else quitGenre();
   return;
 }
 if(d.gmremove&&g.id&&!g.count&&g.mode==='edit'){
   g.mode='remove';genreDialog();return;
 }
 if(!d.gmapply)return;
 const remove=g.mode==='remove';
 const name=remove?'':g.text.trim();
 if(!remove){
   if(!name)return genreError('Введи название жанра.');
   if(name.length>60)return genreError('Название длиннее 60 символов.');
   if(name===g.old){quitGenre();return}
   if(state.genreInfo.some(x=>x.id!==g.id&&x.name.trim().toLocaleLowerCase('ru')===name.toLocaleLowerCase('ru')))
     return genreError('Жанр с таким названием уже существует.');
 }else if(!g.id||g.count)return genreError('Удалить можно только пустой жанр.');
 const request={id:g.id,old:g.old,name,op:remove?'delete':g.id?'rename':'create',confirmed:remove};
 g.busy=true;
 for(const el of $('#modal').querySelectorAll('input'))el.disabled=true;
 $('#gm-error').textContent='';
 if(demoEditor)changeDemoGenre(request);
 else send('changeGenre',JSON.stringify(request));
}
function genreChanged(data){
 const op=data.genreResult;
 if(genreDraft&&genreDraft.busy){
  if(!['create','rename','delete'].includes(op)){
    genreError('Список обновлён. Проверь данные перед сохранением.');return;
  }
  const name=genreDraft.text.trim();
  if(op==='create'||(op==='rename'&&!canon(name).includes(canon(groupQuery))))groupQuery='';
  if(op==='create')groupMode='all';
  quitGenre();
  notify(op==='create'?'Жанр добавлен':op==='rename'?'Название жанра изменено':'Пустой жанр удалён');
 }else if(op==='refresh')notify('Справочник обновлён');
}

// Шаблоны для показа в редакторе. Delphi сам выбирает команду по номеру.
const statements=[["Каталог с жанрами", "SELECT F.[title] AS [Фильм], F.[director] AS [Режиссёр], G.[genre_name] AS [Жанр]\nFROM [Films] AS F INNER JOIN [Genres] AS G ON F.[genre_id] = G.[id]\nORDER BY F.[title], F.[id]"], ["Фильмы выбранного жанра", "SELECT F.[title] AS [Фильм], G.[genre_name] AS [Жанр]\nFROM [Films] AS F INNER JOIN [Genres] AS G ON F.[genre_id] = G.[id]\nWHERE G.[genre_name] = :pGenreName\nORDER BY F.[title], F.[id]"], ["Рейтинг от заданного значения", "SELECT [title] AS [Фильм], [rating] AS [Рейтинг]\nFROM [Films] WHERE [rating] >= :pMin\nORDER BY [rating] DESC, [title], [id]"], ["Фильмы по годам", "SELECT [title] AS [Фильм], [release_year] AS [Год]\nFROM [Films] WHERE [release_year] BETWEEN :pFrom AND :pTo\nORDER BY [release_year], [title], [id]"], ["Десять лучших фильмов", "SELECT TOP 10 [title] AS [Фильм], [rating] AS [Рейтинг]\nFROM [Films] WHERE [rating] IS NOT NULL\nORDER BY [rating] DESC, [title], [id]"], ["Количество фильмов по жанрам", "SELECT G.[genre_name] AS [Жанр], COUNT(F.[id]) AS [Фильмов]\nFROM [Genres] AS G LEFT JOIN [Films] AS F ON G.[id] = F.[genre_id]\nGROUP BY G.[genre_name]\nORDER BY COUNT(F.[id]) DESC, G.[genre_name]"], ["Средний рейтинг по жанрам", "SELECT G.[genre_name] AS [Жанр], COUNT(F.[rating]) AS [Оценок], AVG(F.[rating]) AS [Средний рейтинг]\nFROM [Genres] AS G LEFT JOIN [Films] AS F ON G.[id] = F.[genre_id]\nGROUP BY G.[genre_name]\nORDER BY AVG(F.[rating]) DESC, G.[genre_name]"], ["Средняя длительность", "SELECT AVG([duration_min]) AS [Среднее минут] FROM [Films]"], ["Без имени файла постера", "SELECT [title] AS [Фильм], [release_year] AS [Год]\nFROM [Films] WHERE [photo] IS NULL OR Len(Trim([photo])) = 0\nORDER BY [title], [id]"], ["Без оценки", "SELECT [title] AS [Фильм], [release_year] AS [Год]\nFROM [Films] WHERE [rating] IS NULL\nORDER BY [title], [id]"], ["Количество фильмов по режиссёрам", "SELECT [director] AS [Режиссёр], COUNT([id]) AS [Фильмов]\nFROM [Films] GROUP BY [director]\nORDER BY COUNT([id]) DESC, [director]"], ["Самые короткие и длинные", "SELECT F.[title] AS [Фильм], F.[duration_min] AS [Минуты]\nFROM [Films] AS F\nWHERE F.[duration_min] = (SELECT MIN(A.[duration_min]) FROM [Films] AS A)\nOR F.[duration_min] = (SELECT MAX(B.[duration_min]) FROM [Films] AS B)\nORDER BY F.[duration_min], F.[title], F.[id]"], ["Жанр «Боевик»", "SELECT F.[title] AS [Фильм], G.[genre_name] AS [Жанр]\nFROM [Films] AS F INNER JOIN [Genres] AS G ON F.[genre_id] = G.[id]\nWHERE G.[genre_name] = 'Боевик'\nORDER BY F.[title], F.[id]"], ["Годы 2025–2026", "SELECT [title] AS [Фильм], [release_year] AS [Год]\nFROM [Films]\nWHERE [release_year] BETWEEN 2025 AND 2026\nORDER BY [release_year], [title], [id]"], ["Фильмы и жанры", "SELECT F.[title] AS [Фильм], F.[director] AS [Режиссёр], G.[genre_name] AS [Жанр]\nFROM [Films] AS F INNER JOIN [Genres] AS G ON F.[genre_id] = G.[id]\nORDER BY G.[genre_name], F.[title], F.[id]"], ["По рейтингу ↓", "SELECT [title] AS [Фильм], [rating] AS [Рейтинг]\nFROM [Films]\nWHERE [rating] IS NOT NULL\nORDER BY [rating] DESC, [title], [id]"], ["По жанрам", "SELECT G.[genre_name] AS [Жанр], COUNT(F.[id]) AS [Фильмов]\nFROM [Genres] AS G LEFT JOIN [Films] AS F ON G.[id] = F.[genre_id]\nGROUP BY G.[genre_name]\nORDER BY COUNT(F.[id]) DESC, G.[genre_name]"]];
const sq={id:6,source:'catalog',genre:'Боевик',score:'7,5',yearA:'2025',yearB:'2026',search:'',drafts:{},result:null,error:'',busy:false};
Object.assign(paths,{db:'M4 5a8 3 0 1 0 16 0 8 3 0 1 0-16 0v14a8 3 0 0 0 16 0V5M4 12a8 3 0 0 0 16 0',execute:'M6 4l13 8-13 8Z',download:'M12 3v12m-5-5 5 5 5-5M4 15v5h16v-5',restore:'M3 4v6h6M3 10a9 9 0 1 1 2 8'});
const studyMode=()=>sq.source==='study';
function sqlTemplate(){
 const n=Number(sq.score.trim().replace(',','.'));
 return statements[sq.id-1][1].replace(':pMin',Number.isFinite(n)&&n>0?String(+(n-0.000001).toFixed(7)):String(n))
 .replace(':pFrom',()=>sq.yearA).replace(':pTo',()=>sq.yearB).replace(':pGenreName',()=>"'"+sq.genre.replace(/'/g,"''")+"'");
}
function sqlText(){return (studyMode()?sq.drafts[sq.id]:undefined)??sqlTemplate()}
function sqlHighlight(text){
 const pattern=/'(?:''|[^'])*'?|\[[^\]]*\]|\b(?:SELECT|DISTINCT|TOP|AS|FROM|LEFT|RIGHT|INNER|OUTER|ON|JOIN|WHERE|AND|OR|ORDER|GROUP|BY|ASC|DESC|NOT|IS|NULL|BETWEEN|HAVING|LIKE|TRUE|FALSE)\b|\b(?:LEN|TRIM|AVG|COUNT|MAX|MIN|SUM|ROUND|ABS|UCASE|LCASE|YEAR)\b|\b\d+(?:\.\d+)?\b/gi;
 let s='',i=0;
 for(const m of text.matchAll(pattern)){
  const t=m[0],c=t[0]==='['?'field':t[0]==="'"?'str':/^\d/.test(t)?'num':/^(AVG|COUNT|SUM|MIN|MAX|LEN|TRIM|ROUND|ABS|UCASE|LCASE|YEAR)$/i.test(t)?'fun':'key';
  s+=esc(text.slice(i,m.index))+'<span class="sq-'+c+'">'+esc(t)+'</span>';i=m.index+t.length;
 }
 return s+esc(text.slice(i))+'\n';
}
function sqlLines(text){return text.split('\n').map((_,i)=>i+1).join('\n')}
function sqlList(){
 const find=canon(sq.search);
 const list=statements.map(([name,code],i)=>({name,code,id:i+1})).filter(v=>!find||canon(v.id+' '+v.name+' '+v.code).includes(find));
 return [false,true].map(quick=>{
  const rows=list.filter(v=>(v.id>12)===quick);
  return !rows.length?'':'<div class="sq-group">'+(quick?'Быстрые запросы':'Библиотека')+'<span>'+rows.length+'</span></div>'+rows.map(v=>tap('sqlpick',v.id,'sq-item'+(v.id===sq.id?' chosen':''),'<small>'+String(v.id).padStart(2,'0')+'</small><span>'+esc(v.name)+'</span>',v.name)).join('');
 }).join('')||'<p class="sq-hint">Совпадений нет. Измени текст поиска.</p>';
}
function sqlParams(){
 if(studyMode())return '';
 const field=(key,label,size)=>'<label>'+label+' <input id="sq-'+key+'" value="'+esc(sq[key])+'" maxlength="'+size+'" inputmode="decimal" autocomplete="off"></label>';
 if(sq.id===2)return '<label>Жанр <select id="sq-genre">'+state.genres.map(g=>'<option value="'+esc(g)+'"'+(g===sq.genre?' selected':'')+'>'+esc(g)+'</option>').join('')+'</select></label>';
 if(sq.id===3)return field('score','Рейтинг от',6);
 if(sq.id===4)return field('yearA','С',4)+field('yearB','по',4);
 return '';
}
function sqlResult(){
 const r=sq.result;
 const stats=r?'<div class="sq-stats"><span>Строк <b>'+r.rows.length+'</b></span><span>Столбцов <b>'+r.columns.length+'</b></span><span>'+icon('clock')+esc(r.ms)+' мс</span></div>':'';
 const top='<div class="sq-row"><h3>'+icon('rows')+' Результат</h3>'+stats+(r?tap('sqlcsv',1,'sq-csv',icon('download')+'CSV','Сохранить результат в CSV'):'')+'</div>';
 if(!r)return top+'<div role="status" class="sq-empty'+(sq.error?' sq-error':'')+'">'+(sq.error?esc(sq.error):sq.busy?'Выполняется запрос…':icon('rows')+'<span>Здесь появятся строки и время выполнения запроса.</span>')+'</div>';
 return top+'<div class="sq-scroll"><table><thead><tr><th>№</th>'+r.columns.map(c=>'<th>'+esc(c)+'</th>').join('')+'</tr></thead><tbody>'+r.rows.map((row,i)=>'<tr><td>'+(i+1)+'</td>'+row.map(v=>'<td>'+(v==null?'<em>NULL</em>':v===''?'<em>Пустая строка</em>':esc(v))+'</td>').join('')+'</tr>').join('')+'</tbody></table></div>'+(r.rows.length?'':'<div class="sq-empty">Запрос выполнен. Подходящих записей нет.</div>');
}
let hideLibrary=false;
function sqlPage(){
 if(!state.genres.includes(sq.genre))sq.genre=state.genres[0]||'';
 const study=studyMode(),text=sqlText(),params=sqlParams();
 const hint=study?(demoEditor?'В HTML можно менять текст. Свой SELECT запускается в приложении Delphi.':state.hasStudy?'study.accdb · один SELECT из Films и Genres':'Для запуска нужна копия study.accdb рядом с основной базой.'):(demoEditor?'Демо · встроенные данные':'Весь каталог · только чтение');
 const source=(key,label)=>tap('sqlsource',key,sq.source===key?'chosen':'',label,key==='catalog'?'Каталог':'Учебная копия');
 return '<section id="sq"><header class="cat-header"><div class="cat-heading"><h1>SQL-запросы</h1></div><div class="sq-source">'+source('catalog',icon('db')+'Каталог')+source('study',icon('edit')+'Учебная копия')+'</div></header>'+
 '<div class="sq-grid'+(hideLibrary?' expanded':'')+'"><aside class="panel" id="sq-list" aria-label="Библиотека запросов">'+sqlList()+'</aside><div class="sq-work">'+
 '<section class="panel sq-edit"><div class="desk-caption">'+tap('sqpanel',1,'sq-csv',icon('rows')+(hideLibrary?'Показать запросы':'Скрыть список'),'Переключить библиотеку запросов')+' Запрос '+String(sq.id).padStart(2,'0')+' / '+statements.length+'</div><div class="sq-row"><h3>'+icon('code')+' '+esc(statements[sq.id-1][0])+'</h3>'+(study?tap('sqlreset',1,'sq-csv',icon('restore')+'Шаблон','Вернуть исходный запрос'):'<span class="sq-chip">SELECT</span>')+'</div>'+
 (params?'<div class="sq-params">'+params+'</div>':'')+
 '<div class="sq-code"><pre aria-hidden="true" id="sq-lines">'+sqlLines(text)+'</pre><pre aria-hidden="true" id="sq-paint">'+sqlHighlight(text)+'</pre><textarea wrap="off" maxlength="6000" id="sq-text" aria-label="SQL" spellcheck="false" autocorrect="off" autocapitalize="off" '+(study&&!sq.busy?'':'readonly')+'>'+esc(text)+'</textarea></div>'+
 '<div class="sq-row sq-actions"><span class="sq-note">'+esc(hint)+'</span><kbd>Ctrl + Enter</kbd>'+tap('sqlrun',1,'sq-run',icon('execute')+'Выполнить','Выполнить запрос')+'</div></section>'+
 '<section id="sq-res" aria-live="polite" class="panel">'+sqlResult()+'</section></div></div></section>';
}
function sqlInvalidate(){
 sq.result=null;sq.error='';sq.busy=false;
}
function sqlRead(){
 const field=$('#sq-text');if(!field)return;
 if($('#search').value!==sq.search){sq.search=$('#search').value;if(hideLibrary&&sq.search){hideLibrary=false;$('#sq .sq-grid').classList.remove('expanded');$('[data-sqpanel]').lastChild.textContent='Скрыть список'}$('#sq-list').innerHTML=sqlList()}
 let changed=false;
 if(!sq.busy){
  if(studyMode()){
   if(field.value!==sqlText()){sq.drafts[sq.id]=field.value;changed=true}
  }else{
   const keys=({2:['genre'],3:['score'],4:['yearA','yearB']})[sq.id]||[];
   for(const key of keys){
    const el=$('#sq-'+key);if(el&&el.value!==sq[key]){sq[key]=el.value;changed=true}
   }
   if(changed)field.value=sqlText();
  }
 }
 const paint=$('#sq-paint'),lines=$('#sq-lines');
 if(changed){
   sqlInvalidate();$('#sq-res').innerHTML=sqlResult();
   paint.innerHTML=sqlHighlight(field.value);lines.textContent=sqlLines(field.value);
 }
 if(paint.scrollTop!==field.scrollTop)paint.scrollTop=field.scrollTop;
 if(paint.scrollLeft!==field.scrollLeft)paint.scrollLeft=field.scrollLeft;
 if(lines.scrollTop!==field.scrollTop)lines.scrollTop=field.scrollTop;
}
function sqlRefresh(){
 if(page!=='sql')return;
 const y=$('#sq-list')?.scrollTop||0;
 render();$('#sq-list').scrollTop=y;
}
function sqlReply(m){
 sq.busy=false;
 if(m.kind==='sqlNotice'){notify(m.detail);return}
 sq.error='';sq.result=null;
 if(m.kind==='sqlError')sq.error=m.detail;
 else try{sq.result=JSON.parse(m.detail)}catch(e){sq.error='Не удалось прочитать результат.'}
 if(page==='sql'){
  $('#sq-res').innerHTML=sqlResult();
  $('#sq-text').readOnly=!studyMode();
  sqlRead();
 }
}
function sqlExecute(){
 if(sq.busy||pendingCommand)return;
 sqlRead();sqlInvalidate();
 const payload=studyMode()?{source:'study',text:sqlText()}:{source:'catalog',id:sq.id,genre:sq.genre,score:sq.score,yearA:sq.yearA,yearB:sq.yearB};
 if(demoEditor){demoQuery(payload);return}
 sq.busy=true;$('#sq-text').readOnly=true;$('#sq-res').innerHTML=sqlResult();
 send('runQuery',JSON.stringify(payload));
}
function sqlAction(d){
 if(d.sqpanel){hideLibrary=!hideLibrary;$('#sq .sq-grid').classList.toggle('expanded',hideLibrary);
  $('[data-sqpanel]').lastChild.textContent=hideLibrary?'Показать запросы':'Скрыть список';
  return
 }
 if(sq.busy||pendingCommand)return;
 if('sqlrun'in d){sqlExecute();return}
 if('sqlcsv'in d){
  if(!sq.result){notify('Сначала выполни запрос');return}
  if(demoEditor)demoSqlCSV();else send('queryCSV');
  return;
 }
 if('sqlpick'in d)sq.id=+d.sqlpick;
 else if('sqlsource'in d){if(d.sqlsource===sq.source)return;sq.source=d.sqlsource}
 else if('sqlreset'in d)delete sq.drafts[sq.id];
 else return;
 sqlInvalidate();sqlRefresh();
}

const lab={mode:'film',log:'',search:'',busy:'',error:'',confirm:false,fields:{}};
const labKeys=()=>lab.mode==='film'?['title','director','year','duration','rating']:['name'];
function labTap(key,body,cls='sq-csv'){return tap('oop',key,cls,body,body)}
function oopLog(){
 const lines=lab.log.split(/\r\n?|\n/).filter(x=>x.trim());
 const rows=lines.map((text,i)=>({text,i})).filter(x=>canon(x.text).includes(canon(lab.search))).reverse();
 return '<div class="sq-row"><h3>'+icon('rows')+' Журнал <small>'+rows.length+' из '+lines.length+'</small></h3>'+(lines.length?labTap('clear','Очистить'):'')+'</div>'+
 (lab.confirm?'<div class="op-confirm">Очистить весь журнал в обоих режимах? '+labTap('cancel','Отмена')+labTap('yes','Очистить всё','op-danger')+'</div>':'')+
 (rows.length?'<div class="op-scroll">'+rows.map(({text,i})=>'<div class="op-line"><small>'+String(i+1).padStart(2,'0')+'</small><div>'+esc(text).split(' | ').join('<br>')+'</div></div>').join('')+'</div>':
 '<div class="sq-empty">'+icon('code')+(lines.length?'Совпадений нет. Очисти поиск.':'Здесь появятся созданные фильмы и жанры.')+'</div>');
}
function oopPage(){
 const film=lab.mode==='film',type=film?'TFilm':'TGenre';
 const field=(k,l,p,n)=>'<label>'+l+'<input id="op-'+k+'" placeholder="'+esc(p)+'" maxlength="'+n+'" value="'+esc(lab.fields[k])+'" autocomplete="off"></label>';
 return '<section id="sq" class="op"><header class="cat-header"><div class="cat-heading"><h1>Практика ООП</h1></div><div class="sq-source">'+labTap('newfilm','Фильм',film?'chosen':'')+labTap('newgenre','Жанр',film?'':'chosen')+'</div></header><div class="op-grid"><div class="sq-work"><section class="panel"><div class="sq-row"><h3>'+icon('plus')+' Новый объект</h3><small>'+type+'</small></div>'+
 '<div class="op-form">'+(film?field('title','Название фильма','Интерстеллар',150)+field('director','Режиссёр','Кристофер Нолан',120)+'<div class="op-three">'+field('year','Год','2014',4)+field('duration','Минуты','169',9)+field('rating','Рейтинг','0–10',8)+'</div><small>Оставь рейтинг пустым для фильма без оценки.</small>':field('name','Название жанра','Фантастика',60))+
 (lab.error?'<div role="alert" class="op-error">'+esc(lab.error)+'</div>':'')+'</div><div class="sq-row">'+labTap('add','Создать '+type,'sq-run')+labTap('examples','Загрузить 3 фильма')+'</div></section>'+
 '<details open class="panel code-example"><summary>Как работает '+type+'</summary><pre class="op-code"><span>Item</span> := '+type+'.Create('+(film?'TitleText, DirectorText,\n  Y, Minutes<span id="op-score">'+(String(lab.fields.rating||'').trim()?', Score':'')+'</span>':'GenreName')+');\n<b>try</b>\n  ShowItem(Item);\n<b>finally</b>\n  Item.Free;\n<b>end</b>;</pre><p>Оба класса наследуют TCatalogItem. Внутри ShowItem вызов Item.GetInfo выбирает реализацию для '+(film?'фильма':'жанра')+'. После Free в журнале остаётся текст.</p></details></div>'+
 '<section class="panel object-journal"><div id="op-log">'+oopLog()+'</div><p>Журнал общий с табличным режимом. Записи не сохраняются в Access.</p></section></div></section>';
}
function oopRead(){
 if(lab.busy)return;
 for(const k of labKeys()){
  const el=$('#op-'+k);
  if(el)lab.fields[k]=el.value;
 }
 const scoreArg=$('#op-score');
 if(scoreArg){
   const arg=String(lab.fields.rating||'').trim()?', Score':'';
   if(scoreArg.textContent!==arg)scoreArg.textContent=arg;
 }
 const term=$('#search').value;
 if(term!==lab.search){lab.search=term;lab.confirm=false;$('#op-log').innerHTML=oopLog()}
}
function oopReply(kind,text){
 const op=lab.busy;lab.busy='';lab.confirm=false;
 if(kind==='oopError')lab.error=text;
 else{
  lab.log=text;lab.error='';lab.search='';
  if(op==='film'||op==='genre')for(const k of labKeys())lab.fields[k]='';
  if(op==='clear')lab.fields={};
 }
 if(page==='oop')render();
}
function oopAction(key){
 if(lab.busy||pendingCommand)return;
 oopRead();lab.error='';
 if(key==='newfilm'||key==='newgenre'){lab.mode=key.slice(3);lab.confirm=false;render();return}
 if(key==='clear'||key==='cancel'){lab.confirm=key==='clear';render();return}
 if(key==='yes'&&!lab.confirm)return;
 const op=key==='yes'?'clear':key==='add'?lab.mode:key;
 if(!['clear','film','genre','examples'].includes(op))return;
 lab.busy=op;
 const payload={op,...lab.fields};
 if(demoEditor)demoPractice(payload);else send('practice',JSON.stringify(payload));
}

const prefDefaults={theme:'glass',start:'home',view:'tiles',size:'24',rotate:'15',preview:'on',motion:'on'};
const prefOptions={
 theme:['Цвет интерфейса',['glass','Классика'],['ocean','Океан'],['plum','Слива'],['night','Графит']],
 start:['Стартовая страница',...pages],
 view:['Вид каталога',['tiles','Карточки'],['rows','Список']],
 size:['Фильмов в ряду жанра',['12','12'],['18','18'],['24','24'],['36','36']],
 rotate:['Смена баннера',['10','10 сек'],['15','15 сек'],['30','30 сек'],['0','Вручную']],
 preview:['Фоновый трейлер на главной и в карточке фильма',['on','Показывать'],['off','Только постер']],
 motion:['Анимация интерфейса',['on','Включена'],['off','Выключена']]
};
let prefs={...prefDefaults},draftPrefs={...prefs},savingPrefs=false,prefSearch='',prefMessage='';
function prefStyle(p){
 document.body.dataset.theme=p.theme;
 document.body.dataset.motion=p.motion;
}
function setPrefs(raw,first){
 let p={};
 try{p=JSON.parse(raw)||{}}catch(e){}
 const clean={...prefDefaults};
 for(const k of Object.keys(clean))if(prefOptions[k].slice(1).some(([v])=>v===p[k]))clean[k]=p[k];
 if(first||prefs.view!==clean.view)layout=clean.view;
 if(first||prefs.size!==clean.size){batch=Number(clean.size)}
 prefs=clean;draftPrefs={...clean};prefStyle(clean);
 if(first&&!demoEditor){page=clean.start;if(page==='reports')startReport()}
}
let aboutOpen=false;
function aboutInfo(){
 const version=String(state.appVersion||'1.0.0');
 const author='Дудник Артём Сергеевич', group='ВТГК · 24-ИС-1 · 2026';
 const tech=['Delphi 12','VCL','ADO','Microsoft Access','WebView2','Win64'];
 const matches=canon(['О программе','Cinema 2.0 Studio','Автор','Версия',author,group,version,...tech].join(' ')).includes(canon(prefSearch));
 if(!matches)return '';
 const expanded=aboutOpen||!!canon(prefSearch);
 return '<div class="pf-about">'+tap('aboutinfo','toggle','pf-info','<span class="pf-symbol">'+icon('film')+'</span><span><strong>О программе</strong><small>Cinema 2.0 · '+esc(version)+'</small></span>'+icon(expanded?'down':'next'),expanded?'Свернуть сведения':'О программе')+
 (expanded?'<article id="pf-details" class="pf-details"><small>STUDIO</small><h2>Cinema 2.0</h2><p>Версия '+esc(version)+(demoEditor?' · Демоверсия':'')+'<br>Учебный каталог фильмов по курсу объектно-ориентированного программирования.</p><small>АВТОР</small><p><strong>'+author+'</strong><br>'+group+'</p><div class="pf-tech">'+tech.map(t=>'<span>'+t+'</span>').join('')+'</div></article>':'')+'</div>';
}
function prefPage(){
 const groupTitles={theme:'Оформление',start:'Запуск и каталог',rotate:'Баннер и анимация'};
 const groups=Object.entries(prefOptions).filter(([k,values])=>canon(values.flat().join(' ')).includes(canon(prefSearch))).map(([key,[title,...items]])=>
 (groupTitles[key]&&!prefSearch?'<h2 class="setting-heading">'+groupTitles[key]+'</h2>':'')+'<section class="pf-row"><h3>'+title+'</h3><div class="pf-choices">'+items.map(([v,t])=>tap('pref',key+'='+v,'pf-option '+(draftPrefs[key]===v?'pf-on':''),(key==='theme'?'<i class="pf-color pf-'+v+'"></i>':'')+esc(t),title+' · '+t+(draftPrefs[key]===v?' · выбрано':''))).join('')+'</div></section>').join('');
 const dirty=Object.keys(prefs).some(k=>prefs[k]!==draftPrefs[k]);
 return '<section id="sq" class="pf"><header class="cat-header"><div class="cat-heading"><h1>Настройки</h1></div>'+tap('pref','reset','sq-csv','По умолчанию','Восстановить стандартные значения')+'</header>'+
 '<div class="pf-grid"><div class="panel">'+((groups+aboutInfo())||'<div class="sq-empty">Совпадений нет. Очисти поиск.</div>')+'</div>'+
 '<aside class="panel"><div class="pf-scene"><div>'+$('.wrap .logo').outerHTML+' CINEMA</div><strong>'+prefOptions.theme.slice(1).find(a=>a[0]===draftPrefs.theme)[1]+'</strong><div class="pf-mock '+draftPrefs.view+'"><i></i><i></i><i></i></div></div>'+
 (studio?'<h3>Управление каталогом</h3>':'<h3>Мой профиль</h3><p>Фильмов в выборке · '+current().length+'</p>'+tap('page','saved','sq-csv',icon('heart')+' Избранное · '+current().filter(f=>f.fav).length,'Открыть избранное'))+'<h3>Настройки на этом компьютере</h3><p>'+(demoEditor?'В демоверсии настройки действуют до перезагрузки.':'Сохраняется на этом компьютере для текущего пользователя Windows.')+'</p><p>Стартовая страница изменится при следующем запуске.</p>'+
 '<div class="pf-state" role="status">'+esc(savingPrefs?'Сохранение…':prefMessage||(dirty?'Есть несохранённые изменения':'Настройки применены'))+'</div><div class="pf-actions">'+tap('pref','cancel','sq-csv','Отменить','Отменить изменения')+tap('pref','save','sq-run','Сохранить','Сохранить настройки')+'</div></aside></div></section>';
}
function prefReply(kind,detail){
 savingPrefs=false;
 if(kind==='prefsOK'){setPrefs(detail,false);prefMessage=demoEditor?'Применено в демоверсии':'Настройки сохранены'}
 else prefMessage='Не удалось сохранить. '+detail;
 if(page==='settings')render();else notify(prefMessage);
}
function prefAction(action){
 if(savingPrefs||pendingCommand)return;
 prefMessage='';
 if(action==='save'){
  const raw=JSON.stringify(draftPrefs);
  if(demoEditor){prefReply('prefsOK',raw);return}
  savingPrefs=true;send('savePrefs',raw);
 }else if(action==='cancel'||action==='reset'){
  draftPrefs={...(action==='cancel'?prefs:prefDefaults)};prefSearch='';
 }else{
  const [key,v]=action.split('=');
  if(!Object.hasOwnProperty.call(prefOptions,key)||!prefOptions[key].slice(1).some(a=>a[0]===v))return;
  draftPrefs[key]=v;
 }
 prefStyle(draftPrefs);render();
}

function receive(m){
 if(pendingHeart&&(m.type==='notice'||m.type==='editor')){
   pendingCommand=null;finishHeart(m.text||m.detail||'Не удалось обновить избранное.');return
 }

 if(m.type==='editor'&&String(m.kind).startsWith('prefs')){pendingCommand=null;prefReply(m.kind,m.detail);return}
 if(m.type==='editor'&&String(m.kind).startsWith('oop')){pendingCommand=null;oopReply(m.kind,m.detail);return}
 if(m.type==='editor'&&String(m.kind).startsWith('sql')){pendingCommand=null;sqlReply(m);return}
 if(m.type==='editor'&&m.kind==='genreError'){pendingCommand=null;genreError(m.detail);return}
 if(m.type==='editor'){pendingCommand=null;editorReply(m);return}
 if(m.type==='data'){
   pendingCommand=null;
   for(const el of document.querySelectorAll('.activation:checked'))el.checked=false;
   sqlInvalidate();
   if(typeof m.data.practice==='string'){lab.log=m.data.practice;lab.busy='';lab.confirm=false}
   if(!catalogShown)setPrefs(m.data.preferences,true);
   genreChanged(m.data);
   showData(m.data);
   if(pendingHeart)finishHeart();
   catalogShown=true;
   if(m.data.savedId&&editor)afterCommit(m.data.savedId);
   else if(editor&&editor.busy)editorReply({kind:'error',detail:'Каталог обновлён. Проверь изменения перед сохранением.'});
 }
 if(m.type==='notice')notify(m.text);
}
const output=kind=>{if(editor||genreDraft)return;
 if(page==='oop'){if(kind==='add')oopAction('newfilm');else notify('Экспорт каталога доступен на вкладке «Фильмы».');return}
 if(page==='sql'&&kind!=='add'){
   if(kind==='csv'){sqlRead();sqlAction({sqlcsv:1})}
   else notify('Для результата SQL доступен экспорт в CSV. Для отчёта по каталогу открой «Отчёты».');
   return;
 }
 if(kind==='add'){beginEdit();return}const l=filtered();if(!l.length){notify('Нет фильмов в выборке');return}send(kind,l.map(f=>f.id).join(','))};
function activate(d){
 if(d.fdheart){changeHeart(d.fdheart);return}
 if(pendingHeart&&(d.edit||d.del||d.fdheart))return;

 if(d.fdpause){
  const root=$('#modal .fd');
  if(!root)return;
  const pause=root.dataset.paused!=='yes';
  root.dataset.paused=pause?'yes':'no';
  const btn=root.querySelector('.fd-pause');
  btn.querySelector('span').textContent=pause?'▶':'Ⅱ';
  btn.title=pause?'Запустить фоновый трейлер':'Остановить фоновый трейлер';
  btn.querySelector('input').setAttribute('aria-label',btn.title);
  resetBanner();return
 }
 if(d.fdtab){$('#modal .fd')?.changeView(d.fdtab);return}
 if(d.fdexpand){
  const root=$('#modal .fd');
  if(!root)return;
  const expanded=root.classList.toggle('expanded');
  const button=root.querySelector('.fd-expand');
  const title=expanded?'Свернуть':'Читать полностью';
  button.querySelector('input').setAttribute('aria-label',title);
  button.querySelector('input').nextSibling.nodeValue=title+' ';
  if(!expanded)$('#modal').scrollTop=0;
  return
 }
 if(d.goback){previousScreen();return}
 if(d.hbpause){pausedBanner=!pausedBanner;advanceBanner(0);return}
 if(d.detail||d.edit||d.page)resetBanner();
 if(d.playclip||d.ytclip){playClip(lookup(d.playclip||d.ytclip),!!d.ytclip);return}
 if(d.watchyt){watchYT(lookup(d.watchyt));return}
 if(d.trctrl){clipControl(d.trctrl);return}
 if(playing)stopClip();
 if(page==='settings'){
  if(savingPrefs)return;
  if(d.aboutinfo){
   aboutOpen=!(aboutOpen||!!canon(prefSearch));prefSearch='';render();
   if(aboutOpen)$('#pf-details')?.scrollIntoView({block:'nearest'});
   return
  }
  if(d.pref){prefAction(d.pref);return}
  if(d.page&&d.page!=='settings'){draftPrefs={...prefs};prefStyle(prefs);prefSearch='';prefMessage=''}
 }
 if(page==='oop'&&d.oop){oopAction(d.oop);return}
 if(page==='sql'&&!('page'in d)&&!('cmd'in d)){sqlAction(d);return}
 if('page' in d){
   if($('#modal').open)$('#modal').close();
   const switchMode=d.page==='switchMode', saved=d.page==='saved';
   if(switchMode){
     studio=!studio;
     visits.length=0;
     d={page:studio?'films':'home'};
   }else if(saved)d={page:'films'};
   if(d.page==='home'){studio=false;visits.length=0;homeGenreFilter=''}
   else if(!switchMode&&(page!==d.page||saved||savedOnly&&page==='films'))rememberScreen();
   if(page==='reports'&&d.page!=='reports')endReport();
   if(d.page==='reports'&&page!=='reports')startReport();
   if(d.page==='films'&&(switchMode||saved||savedOnly||page==='genres')){resetCatalog();savedOnly=saved;showFilters=false}
   if(d.page!=='reports')fromGenres=false;
   page=d.page;
   if(page==='home'||page==='genres'){resetCatalog();showFilters=false}
   render();window.scrollTo(0,0);
 }
 else if('drill'in d){
   if(state.genres.includes(d.drill)){genre=genre===d.drill?'':d.drill;render()}
 }
 else if('topic'in d){reportTopic=d.topic;render()}
 else if('rview'in d){numbersOnly=d.rview==='data';render()}
 else if('viewlist'in d){rememberScreen();endReport(true);page='films';fromGenres=false;render();window.scrollTo(0,0)}
 else if('newgenre'in d)openGenreForm();
 else if('managegenre'in d)openGenreForm(d.managegenre);
 else if('syncgenres'in d){
   if(demoEditor){render();notify('Справочник обновлён')}
   else send('refreshGenres');
 }
 else if('groupmode'in d){groupMode=d.groupmode;render()}
 else if('groupsort'in d){groupSort=groupSort==='size'?'name':'size';render()}
 else if('groupreset'in d){groupQuery='';groupMode='all';render()}
 else if('addgenre'in d){
   if(state.genres.includes(d.addgenre))beginEdit(null,d.addgenre);
 }
 else if('homegenre'in d){
   homeGenreFilter=d.homegenre||'';
   document.querySelectorAll('[data-homegenre]').forEach(x=>x.classList.toggle('active',x.dataset.homegenre===homeGenreFilter));
   document.querySelectorAll('[data-rowgenre]').forEach(x=>x.hidden=!!homeGenreFilter&&x.dataset.rowgenre!==homeGenreFilter);
 }
 else if('jump'in d){advanceBanner(Number(d.jump)-heroIndex)}
 else if('genre'in d){
   rememberScreen();
   if(page==='reports')endReport();
   fromGenres=page==='genres'||(page==='films'&&fromGenres);
   if($('#modal').open)$('#modal').close();
   resetCatalog();page='films';genre=d.genre;render();window.scrollTo(0,0);
 }
 else if('clear'in d){resetCatalog();render()}
 else if('facets'in d){showFilters=!showFilters;render()}
 else if('catalogfav'in d){savedOnly=!savedOnly;render()}
 else if('layout'in d){layout=d.layout==='rows'?d.layout:'tiles';render()}
 else if('unpick'in d){
   const k=d.unpick;
   if(k==='genre')genre='';
   else if(k==='search')query='';
   else if(k==='fav')savedOnly=false;
   else if(facetKeys.includes(k))facets[k]='';
   render();
 }
 else if('detail'in d)detail(lookup(d.detail));
 else if('related'in d)detail(lookup(d.related),'next');
 else if('back'in d && trail.length>1){trail.pop();detail(lookup(trail[trail.length-1]),'back')}
 else if('step'in d && current().length){
   advanceBanner(Number(d.step));
 }
 else if('close'in d)$('#modal').close();
 else if('edit'in d){const f=lookup(d.edit);if(f)beginEdit(f)}
 else if('del'in d){$('#modal').close();send('delete',d.del)}
 else if(d.cmd==='add')beginEdit();
 else if('cmd'in d)send(d.cmd);
 else if('out'in d)output(d.out);
}

// Событие input даёт быстрый отклик. Если WebView2 не вызывает обработчики,
// Delphi вызывает ту же функцию из poll(). Один флажок читается один раз.
function readControls(){
 clipTick();
 if(!catalogShown)return;
 const mark=$('input.activation:checked');
 let action=null;
 if(mark){
   mark.checked=false;
   const label=mark.parentElement;
   if(!mark.disabled && label && label.hasAttribute('data-tap'))action=label.dataset;
 }
 if(genreDraft){genreInput();if(action)genreAction(action);return}
 if(editor){if(action)cardAction(action);return}
 if(page==='settings'){
  if(prefSearch!==$('#search').value){prefSearch=$('#search').value;render()}
  if(action)activate(action);return
 }
 if(page==='oop'){oopRead();if(action)activate(action);return}
 if(page==='sql'){sqlRead();if(action)activate(action);return}
 const field=$('#search'), filter=$('#filter'), sort=$('#sort');
 const text=field.value;
 if(page==='genres'){
   if(text!==groupQuery){groupQuery=text;render();window.scrollTo(0,0)}
   if(action)activate(action);
   return;
 }
 const newGenre=filter?filter.value:genre;
 const newOrder=sort?sort.value:order;
 const typed=text!==query;
 let changed=typed||newGenre!==genre||newOrder!==order;
 if((page==='films'||page==='reports')&&showFilters){
  for(const key of facetKeys){
    const control=document.getElementById('cat-'+key);
    if(control&&facets[key]!==control.value){facets[key]=control.value;changed=true}
  }
 }
 if(changed){
   if(typed&&page==='home')rememberScreen();
   query=text; genre=newGenre; order=newOrder;
   if(typed&&page!=='reports')page='films';
   const focusId=document.activeElement?.tagName==='SELECT'?document.activeElement.id:'';
   render();
   if(focusId)document.getElementById(focusId)?.focus({preventScroll:true});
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
$('#modal').addEventListener('cancel',e=>{
 if(genreDraft){e.preventDefault();genreAction({gmclose:'1'});return}
 if(editor){e.preventDefault();cardAction({cancelcard:'1'})}
});
document.addEventListener('scroll',e=>{if(page==='sql'&&e.target.id==='sq-text')sqlRead()},true);
document.addEventListener('keydown',e=>{
 if(e.altKey&&e.key==='ArrowLeft'&&!editor&&!genreDraft&&!$('#modal').open){
   e.preventDefault();if(!e.repeat)previousScreen();return
 }
 if(page==='sql'&&!editor&&!genreDraft&&e.ctrlKey&&e.key==='Enter'){
   e.preventDefault();if(!e.repeat)sqlExecute();return
 }
 if(genreDraft){
   if(e.ctrlKey&&['s','f'].includes(e.key.toLowerCase())){e.preventDefault();return}
   if(e.key==='Enter'&&e.target.id==='gm-name'&&!e.isComposing){
     e.preventDefault();if(!e.repeat){genreInput();genreAction({gmapply:'1'})}return;
   }
 }
 if(editor&&e.ctrlKey&&e.key.toLowerCase()==='s'){e.preventDefault();if(!e.repeat)commitDraft();return}
 if(editor&&e.ctrlKey&&e.key.toLowerCase()==='f'){e.preventDefault();return}
 if(e.ctrlKey&&e.key.toLowerCase()==='f'){e.preventDefault();if($('#modal').open)$('#modal').close();($('#search').scrollIntoView({block:'nearest'}),$('#search').focus())}
 else if(e.key==='Enter'&&e.target.matches('input.activation')&&!e.repeat){
   e.preventDefault();e.target.click();
 }
});
function poll(){
 bannerTick();
 safelyRead();
 const cmd=pendingCommand;
 pendingCommand=null;
 return cmd;
}
return Object.freeze({session,receive,output,poll});
})
