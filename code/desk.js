// Copyright (C) MMVIII - MMXXVII Execute Software.  All rights reserved.
// SPDX-License-Identifier: MIT
// A card owns its editor for its entire lifetime. Repositioning, raising
// and staging only change geometry, never the live text control.
const field=$('pages'), narrow=matchMedia('(max-width:600px)');
function fitNavigation() { $('nav').hidden=narrow.matches }
narrow.addEventListener('change',fitNavigation);
fitNavigation();
field.addEventListener('pointerdown',()=>{if(narrow.matches)$('nav').hidden=true},true);
$('nav').addEventListener('click',e=>{
  if(narrow.matches && e.target.closest('section button'))$('nav').hidden=true;
});
let stage=null, moving=null, zOrder=0, automatic=true, readNotes=false;
let shelf={name:'Notebook',items:[]}, section='', historyList=[], historyAt=-1;
const clamp=(n,min,max)=>Math.max(min,Math.min(max,n));
const viewSize=()=>({w:field.clientWidth,h:field.clientHeight});
function constrain(box) {
  const {w,h}=viewSize();
  const width=Math.min(w,Math.max(300,Math.round(box.w)));
  const height=Math.min(h,Math.max(165,Math.round(box.h)));
  return {x:clamp(Math.round(box.x),0,w-width),y:clamp(Math.round(box.y),0,h-height),w:width,h:height};
}
function place(d,box) {
  const rect=constrain(box), root=d.page;
  Object.assign(root.style,{left:rect.x+'px',top:rect.y+'px',width:rect.w+'px',height:rect.h+'px'});
  root.classList.toggle('compact',rect.w<465);
  root.classList.toggle('slim',rect.w<675);
  root.classList.toggle('rolled',d.folded && !stage);
  root.classList.toggle('staged',d===stage);
  root.hidden=stage?stage!==d:deskView!=='write'&&d!==current;
  sync(d);
}
function refreshDesk() {
  syncLayout();
  const {w,h}=viewSize();
  if(!w||!h)return;
  for (const d of docs.values()) {
    const r=d.rect;
    place(d,d===stage||deskView!=='write'?{x:0,y:0,w,h}:{x:r.x*w,y:r.y*h,w:r.w*w,h:r.h*h});
    d.expand.title=d===stage?'Leave Stage (Esc)':'Stage (Ctrl+Shift+F)';
    d.expand.setAttribute('aria-label',d.expand.title);
    d.fold.disabled=!!stage||deskView!=='write';
    d.fold.title=d.folded?'Unroll':'Roll up';
    d.fold.setAttribute('aria-label',d.fold.title);
    d.fold.setAttribute('aria-expanded',String(!d.folded));
  }
  $('arrange').disabled=!!stage;
  $('deskname').textContent=stage?'Stage':deskView==='write'?'Free desktop':'';
}
function setRect(d,x,y,width,height) {
  const {w,h}=viewSize();
  d.rect={x:x/w,y:y/h,w:width/w,h:height/h};
}
function arrange() {
  if(deskView!=='write'){refreshDesk();return}
  automatic=true;
  const list=[...docs.values()], n=list.length;
  const {w,h}=viewSize();
  if(!n||!w||!h) return;
  const gap=w<700?9:15, inner=w-3*gap;
  if(n===1) setRect(list[0],gap,gap,w-2*gap,h-2*gap);
  else if(n<=3 && w>=690 && h>=380){
    const a=Math.round(inner*(n===3?.56:.5)), b=inner-a;
    setRect(list[0],gap,gap,a,h-2*gap);
    const k=(h-n*gap)/(n-1);
    for(let i=1;i<n;i++)setRect(list[i],a+gap*2,gap+(i-1)*(k+gap),b,k);
  } else {
    const cols=Math.min(Math.ceil(Math.sqrt(n)),Math.max(1,Math.floor(w/340)));
    const rows=Math.min(Math.ceil(n/cols),Math.max(1,Math.floor(h/225)));
    const width=(w-gap*(cols+1))/cols, height=(h-gap*(rows+1))/rows;
    list.forEach((d,i)=>{
      const extra=(Math.floor(i/(cols*rows))%5)*22;
      setRect(d,gap+(i%cols)*(width+gap)+extra,gap+(Math.floor(i/cols)%rows)*(height+gap)+extra,
        width-(n>cols*rows?Math.min(88,width-300):0),height-(n>cols*rows?Math.min(88,height-165):0));
    });
  }
  refreshDesk();
}
function toggleStage(d) {
  cancelDrag(); stage=stage===d?null:d; d.folded=false;
  activate(d); refreshDesk();
}
function changeFold(d) {
  if(stage)return;
  d.folded=!d.folded;
  refreshDesk();
}
function cancelDrag() {
  if(!moving)return;
  const {d}=moving;
  moving=null;d.page.classList.remove('dragging');refreshDesk();
}
function drag(e,d,resize) {
  if(stage || deskView!=='write' || e.button!==0 || e.target.closest('button') || (resize && d.folded))return;
  e.preventDefault();
  const f=field.getBoundingClientRect(), r=d.page.getBoundingClientRect();
  const before={x:r.left-f.left,y:r.top-f.top,w:r.width,h:d.folded?d.rect.h*f.height:r.height};
  moving={d,resize,before,next:before,x:e.clientX,y:e.clientY,pointer:e.pointerId};
  e.currentTarget.setPointerCapture(e.pointerId);
  d.page.classList.add('dragging');
  d.bar.focus({preventScroll:true});
}
document.addEventListener('pointermove',e=>{
  if(!moving||moving.pointer!==e.pointerId)return;
  const {before:r,resize,d}=moving,dx=e.clientX-moving.x,dy=e.clientY-moving.y;
  moving.next=constrain(resize?{...r,w:Math.min(field.clientWidth-r.x,r.w+dx),h:Math.min(field.clientHeight-r.y,r.h+dy)}:{...r,x:r.x+dx,y:r.y+dy});
  place(d,moving.next);
});
document.addEventListener('pointerup',e=>{
  if(!moving||moving.pointer!==e.pointerId)return;
  const {d,next:r,before:b}=moving;
  if(r.x!==b.x||r.y!==b.y||r.w!==b.w||r.h!==b.h) {
    automatic=false;setRect(d,r.x,r.y,r.w,r.h);
  }
  cancelDrag();
});
document.addEventListener('pointercancel',cancelDrag);
new ResizeObserver(()=>{cancelDrag();automatic?arrange():refreshDesk()}).observe(field);
function tool(icon,hint,action) {
  const b=node('button',icon); b.append(glyph(icon));
  b.title=hint;b.setAttribute('aria-label',hint); b.onclick=action; return b;
}
function setReading(d,on) {
  d.reading=on && d.mode==='Markdown';
  if(d.reading) renderNote(d);
  d.reader.hidden=!d.reading;
  d.source.hidden=d.reading;
  d.toggle.hidden=d.mode!=='Markdown';
  const hint=d.reading?'Edit Markdown (Ctrl+E)':'Read Markdown (Ctrl+E)';
  d.toggle.title=hint; d.toggle.setAttribute('aria-label',hint);
  d.toggle.replaceChildren(glyph(d.reading?'pencil':'eye'));
  if(current===d)position(d);
  if(!d.reading)sync(d);
}
function mountCard(d) {
  const bar=node('div','framebar'), grip=node('div','grip');
  const caption=node('span','caption'), reader=node('article','reader');
  const source=node('div','source');
  source.append(d.gutter,d.edit.parentNode);
  reader.tabIndex=0; bar.tabIndex=0; bar.title='Drag to move · Double-click for Stage';
  const toggle=tool('eye','Read Markdown',()=>{setReading(d,!d.reading);focusBody(d)});
  const fold=tool('fold','Roll up',()=>changeFold(d));
  const expand=tool('expand','Stage',()=>toggleStage(d));
  const close=tool('close','Close page',()=>closeTab(d));
  Object.assign(d,{bar,caption,reader,source,toggle,fold,expand,folded:false});
  bar.append(glyph(codeMode(d)?'code':'file'),caption,toggle,fold,expand,close);
  d.page.append(bar,source,reader,grip);
  bar.onpointerdown=e=>drag(e,d,false);
  bar.ondblclick=e=>{if(!e.target.closest('button')) toggleStage(d)};
  bar.onkeydown=e=>{
    if(e.target!==bar||e.ctrlKey||e.metaKey||e.altKey)return;
    if(e.key.toLowerCase()==='f'){toggleStage(d);return}
    if(stage || deskView!=='write'||!e.key.startsWith('Arrow'))return;
    e.preventDefault();automatic=false;
    const dx=e.key==='ArrowLeft'?-12:e.key==='ArrowRight'?12:0;
    const dy=e.key==='ArrowUp'?-12:e.key==='ArrowDown'?12:0;
    const {w,h}=viewSize(),r=d.rect;
    const rect=constrain({x:r.x*w+(e.shiftKey?0:dx),y:r.y*h+(e.shiftKey?0:dy),
      w:r.w*w+(e.shiftKey?dx:0),h:r.h*h+(e.shiftKey?dy:0)});
    setRect(d,rect.x,rect.y,rect.w,rect.h);refreshDesk();
  };
  grip.onpointerdown=e=>drag(e,d,true);
  grip.title='Resize page';
  d.page.addEventListener('pointerdown',()=>{if(d!==current)activate(d,false)},true);
  d.page.addEventListener('focusin',()=>{if(d!==current&&!d.page.hidden)activate(d,false)});
  reader.ondblclick=e=>{
    if(e.target.closest('button,a,input'))return;
    const line=Number(e.target.closest('[data-line]')?.dataset.line)||1;
    setReading(d,false); jump(d,line);
  };
  const i=(docs.size-1)%6;
  d.rect={x:.03+i*.045,y:.04+i*.045,w:.64,h:.68};
  setReading(d,readNotes);
  if(automatic)arrange();else refreshDesk();
}
function focusBody(d) {
  if(!d.folded)(d.reading?d.reader:d.edit).focus({preventScroll:true});
}
function remember(d) {
  if(historyList[historyAt]!==d.id) {
    historyList.splice(historyAt+1);historyList.push(d.id);
    if(historyList.length>100)historyList.shift();
    historyAt=historyList.length-1;
  }
}
function goBack(step) {
  let i=historyAt+step;
  while(i>=0&&i<historyList.length) {
    const d=docs.get(historyList[i]);
    if(d && d!==current){historyAt=i;activate(d);return}
    i+=step;
  }
}
function sections() {
  const strip=$('tabs');
  strip.replaceChildren();
  const labels=[...new Set(shelf.items.map(i=>i.section).filter(Boolean))];
  for(const [id,label] of [['','All pages'],[null,'On desk'],...labels.map(s=>[s,s])]) {
    const button=row(label,null,()=>{section=id;$('nav').hidden=false;sections();pageList()});
    button.setAttribute('role','tab');button.setAttribute('aria-selected',String(section===id));
    strip.append(button);
  }
  $('bookname').textContent=shelf.name||'Notebook';
  $('bookname').title=shelf.dir||'Open a folder from the command line or use the current file’s folder';
}
function pageList() {
  const files=$('files');files.replaceChildren();
  const seen=new Set(), term=$('filter').value.toLowerCase();
  function entry(name,mode,dir,d,action) {
    const path=dir+'/'+name;
    if(!name.toLowerCase().includes(term)||seen.has(path))return;
    seen.add(path);
    const display=mode==='Markdown'?noteKey(name):name;
    const item=row((d&&dirty(d)?'• ':'')+display,codeMode({mode})?'code':'file',action,dir?path:name);
    item.classList.toggle('selected',!!d&&d===current);
    if(d)item.append(node('i','live'));
    files.append(item);
  }
  if(!section)for (const d of docs.values())entry(d.name,d.mode,d.dir,d,()=>activate(d));
  if(section!==null)for(const item of shelf.items) {
    if(section && section!==item.section)continue;
    const d=[...docs.values()].find(d=>d.name===item.name && d.dir===item.dir);
    entry(item.name,item.mode,item.dir,d,()=>d?activate(d):send('choice',current,item.id));
  }
  $('filecount').textContent=seen.size;
  if(!seen.size)files.append(node('p','',term?'No matching pages':'No pages here'));
}
$('arrange').onclick=()=>{chooseView('write');for(const d of docs.values())d.folded=false;arrange()};
$('filter').oninput=pageList;
$('prevpage').onclick=()=>goBack(-1);$('nextpage').onclick=()=>goBack(1);
$('book').onclick=()=>send('folder');
$('rescan').onclick=()=>send('rescan');
$('browse').onclick=()=>showFinder('search');
$('allBacks').onclick=()=>showFinder('backlinks');
field.ondblclick=e=>{if(e.target===field)send('new')};
sections();
