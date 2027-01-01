// Copyright (C) MMVIII - MMXXVII Execute Software.  All rights reserved.
// SPDX-License-Identifier: MIT
// The only loaded page is this application bundle. All file content, labels,
// compiler messages and assistant replies are inserted as text nodes.
'use strict';
const $ = id => document.getElementById(id);
const icons = {
  plugins:'M3 3h5v5H3z M10 10h5v5h-5z M3 10h5v5H3z M12.5 2v6 M9.5 5h6',
  browse:'M1 2h10v3 M1 2v13h5 M4 2v13 M14 10a3.5 3.5 0 1 1-7 0 3.5 3.5 0 1 1 7 0 M13 13l3 3',
  write:'M2 2h14v14H2z M9 2v14 M9 9h7',
  proof:'M2 3h14v12H2z M9 3v12 M4.5 6h2 M4.5 9h2 M12 6h1.5 M12 9h1.5 M12 12h1.5',
  connect:'M5 5a2 2 0 1 1-4 0 2 2 0 1 1 4 0 M16 5a2 2 0 1 1-4 0 2 2 0 1 1 4 0 M11 14a2 2 0 1 1-4 0 2 2 0 1 1 4 0 M5 5h7 M4 7l4 5 M13 7l-3 5',
  bond:'M6 11l6-6 M7 6l-4 4a3.5 3.5 0 0 0 5 5l3-3 M11 12l4-4a3.5 3.5 0 0 0-5-5L7 6',
  cut:'M1 9h4V5 M17 9h-4v4 M3 15l4-4 M11 7l4-4',
  prevpage:'M15 9H3 M8 4L3 9l5 5',nextpage:'M3 9h12 M10 4l5 5-5 5',
  book:'M4 2h11v14H4a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2z M6 2v14 M10 2v6l1.5-1L13 8V2',
  rescan:'M15 8A6 6 0 1 0 14 13 M11 8h4V4',
  arrange:'M2 3h14v12H2z M9 3v12 M9 9h7',
  fold:'M3 11h12',expand:'M2 7V2h5 M11 2h5v5 M16 11v5h-5 M7 16H2v-5',
  eye:'M1 9Q9-3 17 9Q9 21 1 9z M11.5 9a2.5 2.5 0 1 1-5 0 2.5 2.5 0 1 1 5 0',
  pencil:'M2 16l1-4L13 2l3 3L6 15z M11 4l3 3',
  sidebar:'M2 3h14v12H2z M6 3v12',
  add:'M3 9h12 M9 3v12',
  open:'M2 14V4h5l2 2h6v2 M2 14l2-6h13l-2 6z',
  save:'M2 2h11l3 3v11H2z M5 2v5h7V2 M5 16v-6h8v6',
  saveas:'M8 16H2V2h10l3 3v2 M5 2v5h6V2 M9 16l1-3 5-5 2 2-5 5z',
  find:'M12 12l4 4 M13 8a5.5 5.5 0 1 1-11 0 5.5 5.5 0 1 1 11 0',
  atoma:'M16 9A7 3.4 -32 1 1 2 9a7 3.4 -32 1 1 14 0 M9 8v2 M4 4l1 1 M13 13l1 1',
  check:'M2 9l4 4L16 3 M12 14h4',
  theme:'M16 9A7 7 0 1 1 2 9a7 7 0 1 1 14 0 M9 2v14 M12 5v8',
  previous:'M4 11l5-5 5 5',next:'M4 7l5 5 5-5',close:'M4 4l10 10 M4 14L14 4',
  file:'M4 2h6l4 4v10H4z M10 2v5h4 M7 10h4 M7 13h3',
  code:'M5 5L1 9l4 4 M13 5l4 4-4 4 M10 3L8 15',link:'M3 15L15 3 M5 3h10v10',
  back:'M7 5L2 10l5 5 M2 10h10a4 4 0 0 0 0-8'
};
function node(tag, cls, text) {
  const el = document.createElement(tag);
  if (cls) el.className=cls;
  if (text!==undefined) el.textContent=text;
  return el;
}
function glyph(key) {
  const ns='http://www.w3.org/2000/svg';
  const svg=document.createElementNS(ns,'svg'), path=document.createElementNS(ns,'path');
  svg.setAttribute('viewBox','0 0 18 18'); svg.setAttribute('aria-hidden','true');
  path.setAttribute('d',icons[key]); svg.append(path); return svg;
}
for(const key of Object.keys(icons)) if($(key)) $(key).prepend(glyph(key));
for(const key of ['hide','dismiss']) $(key).append(glyph('close'));
const docs=new Map(), encoder=new TextEncoder();
let current=null, dismissAction=null, requestSerial=0;
const codeMode=d=>['Ny','Matrix','Hivemind'].includes(d.mode);
const dirty=d=>d.uncertain||d.draft||d.edit.value!==d.baseline;
const title=d=>(dirty(d)?'• ':'')+d.name;
const send=(op,d=current,body='',request='')=>window.nilwebview.post({op,id:d?.id||'',body,request});
function notice(text,error=false) {
  $('notice').textContent=text;
  $('notice').title=text;
  $('notice').classList.toggle('issue',error);
}
function row(label,icon,action,hint) {
  const button=node('button');
  if(typeof icon==='number') button.append(node('small','',icon));
  else if(icon) button.append(glyph(icon));
  button.append(node('span','',label)); button.title=hint||label; button.onclick=action;
  return button;
}
function showPath(d) {
  const shortPath=d.path.split('/').slice(-2).join('  /  ');
  notice(d.uncertain?'Check the last save before closing.':dirty(d)?'Unsaved changes':shortPath||'New document',d.uncertain);
  $('notice').title=d.path||d.name;
}
function activate(d,focus=true) {
  current=d;
  remember(d);
  if(stage)stage=d;
  if(focus)d.folded=false;
  d.page.style.zIndex=++zOrder;
  $('search').hidden=true;
  refreshDesk();refresh();
  if(focus)focusBody(d);
  draw(d);
  showPath(d);
  deliverCard(d);
}
function jump(d,line) {
  activate(d);
  if(d.reading){
    const block=d.reader.querySelector('[data-line="'+line+'"]');
    if(block) {block.scrollIntoView({block:'start'});return}
    setReading(d,false);
  }
  const offset=d.edit.value.split('\n',line-1).reduce((n,s)=>n+s.length+1,0);
  d.edit.focus(); d.edit.setSelectionRange(offset,offset);
  d.edit.scrollTop=Math.max(0,(line-4)*parseFloat(getComputedStyle(d.edit).lineHeight));
  draw(d);
}
function noteKey(file) {return file.split('#')[0].replace(/\.(md|markdown)$/i,'')}
function follow(d,target) {
  const [key,heading]=target.split('#');
  if (!key) return goHeading(docs.get(d.id)||d,heading);
  send('follow',d,target);
}
function goHeading(d,heading) {
  if(!heading) return;
  const hit=d.rows.find(([label,,dest])=>!dest && label.toLowerCase()===heading.toLowerCase());
  if(hit) jump(d,hit[1]); else notice('Heading not found in this note.',true);
}
function navigation() {
  const d=current;
  if(!d) return;
  $('allBacks').disabled=d.mode!=='Markdown'||!d.path;
  for (const id of ['outline','links','backs']) $(id).replaceChildren();
  $('symbols').textContent=codeMode(d)?'Symbols':'Outline';
  for (const [label,line,target] of d.rows) {
    if(target) $('links').append(row(label,'link',()=>follow(d,target),target));
    else $('outline').append(row(label,line,()=>jump(d,line)));
  }
  for (const item of docs.values()) {
    if(item===d || item.mode!=='Markdown' || !d.path || item.dir!==d.dir || d.mode!=='Markdown') continue;
    const link=item.rows.find(([,,target])=>target && noteKey(target)===noteKey(d.name));
    if(link) $('backs').append(row(item.name,'back',()=>jump(item,link[1])));
  }
  if(!$('outline').childElementCount) $('outline').append(node('p','',d.partial?'Index limited for this file':codeMode(d)?'No symbols':'No headings'));
  $('links').parentElement.hidden=$('backs').parentElement.hidden=codeMode(d);
  if(!$('links').childElementCount) $('links').append(node('p','','No outgoing links'));
  if(!$('backs').childElementCount) $('backs').append(node('p','','None in open files'));
}
function refresh() {
  pageList();
  for(const d of docs.values()) {
    d.page.classList.toggle('active',current===d);
    d.caption.textContent=title(d);
    d.caption.title=d.path || d.name;
  }
  $('prevpage').disabled=!historyList.slice(0,historyAt).some(id=>docs.has(id)&&id!==current?.id);
  $('nextpage').disabled=!historyList.slice(historyAt+1).some(id=>docs.has(id)&&id!==current?.id);
  if(!current) return;
  $('rescan').title=shelf.dir?'Refresh notebook':'Use the current file’s folder as a notebook';
  $('check').disabled=!codeMode(current);
  $('save').disabled=$('saveas').disabled=current.edit.readOnly;
  $('language').textContent=current.mode;
  $('format').textContent=current.edit.readOnly?'Read only':'UTF-8 · '+current.eol;
  navigation(); position(current);
}
function position(d) {
  if(current!==d) return;
  const prefix=d.edit.value.slice(0,d.edit.selectionStart);
  const line=prefix.split('\n').length,col=Array.from(prefix.slice(prefix.lastIndexOf('\n')+1)).length+1;
  $('position').textContent=d.reading?'Reading':'Ln '+line+'    Col '+col;
  $('words').textContent=d.edit.readOnly?'':d.words+' words';
  if(d.line!==line) {
    d.line=line;
    if(d.gutter.firstChild) {
      d.gutter.replaceChildren(document.createTextNode(d.numbers.slice(0,line-1).join('\n')+(line>1?'\n':'')),
        node('b','',line),document.createTextNode('\n'+d.numbers.slice(line).join('\n')));
    }
  }
  d.gutter.scrollTop=d.edit.scrollTop;
}
function highlight(d) {
  const s=d.edit.value;
  if(s.length>32768 || d.edit.readOnly) {d.ink.textContent=s+'\n';return}
  const rx=codeMode(d)?/(#[^\n]*|!!![^\n]*)|("(?:[^"\\\n]|\\.)*")|\b(fn|pub|let|mut|if|then|else|end|struct|while|return|import|module|for|in|book|read|public|begin|paragraph|give|value|when|receives|returns|as|is|with|nothing|record)\b/g:
    /(^ {0,3}#{1,6} [^\n]+)|(\[\[[^\]\n]+\]\])|(`[^`\n]+`)/gm;
  const fragment=document.createDocumentFragment(); let cursor=0;
  for(const match of s.matchAll(rx)) {
    if(match.index>cursor) fragment.append(s.slice(cursor,match.index));
    const cls=codeMode(d)?(match[1]?'comment':match[2]?'literal':'kw'):(match[1]?'head':match[2]?'link':'literal');
    fragment.append(node('span',cls,match[0]));
    cursor=match.index+match[0].length;
  }
  fragment.append(s.slice(cursor)+'\n');
  d.ink.replaceChildren(fragment);
}
function sync(d) {
  d.gutter.scrollTop=d.ink.scrollTop=d.edit.scrollTop;
  d.ink.scrollLeft=d.edit.scrollLeft;
}
function draw(d) {
  highlight(d);
  const value=d.edit.value;
  d.words=(value.match(/\S+/g)||[]).length;
  d.numbers=Array.from({length:value.split('\n').length},(_,i)=>i+1);
  d.gutter.textContent=d.numbers.join('\n')+'\n';
  d.line=0; position(d); sync(d);
}
function create(data) {
  const page=node('div','page'), sheet=node('div','sheet'), edit=node('textarea','editor');
  const gutter=node('pre','gutter'), ink=node('pre','ink');
  gutter.setAttribute('aria-hidden','true'); ink.setAttribute('aria-hidden','true');
  edit.wrap='off'; edit.spellcheck=false; edit.autocomplete='off'; edit.setAttribute('autocapitalize','off');
  edit.placeholder='Start typing…'; edit.setAttribute('aria-label',data.name);
  edit.value=data.body; edit.setSelectionRange(0,0); edit.readOnly=data.mode==='Hivemind';
  sheet.append(ink,edit); page.append(gutter,sheet); $('pages').append(page);
  const d={...data,page,edit,ink,gutter,baseline:edit.value,saving:null,uncertain:false};
  page.classList.toggle('prose',!codeMode(d)); docs.set(d.id,d);mountCard(d);
  edit.oninput=()=>{
    draw(d); if(d.dirty!==dirty(d)) {d.dirty=dirty(d);refresh()}
    clearTimeout(d.timer);
    d.timer=setTimeout(()=>{
      if(encoder.encode(edit.value).length<=16384) send('outline',d,edit.value);
      else {d.rows=[]; d.partial=true; navigation();deliverCard(d)}
    },300);
    if(!$('search').hidden) countMatches();
    showPath(d);
    deliverCard(d);
  };
  edit.onscroll=()=>sync(d);
  edit.onkeydown=e=>{
    if(e.key==='Tab' && !e.shiftKey && !edit.readOnly) {
      e.preventDefault(); document.execCommand('insertText',false,'\t');
    }
  };
  edit.ondblclick=e=>{
    if(!e.ctrlKey) return;
    const before=edit.value.lastIndexOf('[[',edit.selectionStart);
    const after=edit.value.indexOf(']]',edit.selectionEnd);
    if(before>=0 && after>=0 && after-before<260) {
      const target=edit.value.slice(before+2,after).split('|')[0].trim();
      if(d.rows.some(r=>r[2]===target)) follow(d,target);
    }
  };
  activate(d);
}
function confirmDiscard(message,action) {
  if($('confirm').open) return;
  for(const box of document.querySelectorAll('dialog[open]'))box.close();
  $('confirm').querySelector('h3').textContent='Discard unsaved changes?';
  $('confirm').querySelector('p').textContent=message;
  $('confirm').showModal(); $('cancel').focus();
  $('accept').onclick=()=>{$('confirm').close();action()};
}
$('cancel').onclick=()=>$('confirm').close();
function closeTab(d) {
  const close=()=>{
    const order=Array.from(docs.values()), i=order.indexOf(d);
    clearTimeout(d.timer); send('close',d); docs.delete(d.id); d.page.remove();pageRemoved(d);
    if(stage===d)stage=null;
    if(automatic)arrange();
    if(!docs.size) {current=null;send('new');refresh()}
    else activate(current===d?order[i+1]||order[i-1]:current);
  };
  if(d.saving!==null) return notice('Finish saving before closing.',true);
  if(dirty(d)) confirmDiscard(d.name+' has changes that have not been saved.',close); else close();
}
function quit() {
  if([...docs.values()].some(d=>d.saving!==null)) return notice('Finish saving before quitting.',true);
  const unsaved=[...docs.values()].filter(dirty);
  if(unsaved.length) confirmDiscard(unsaved.map(d=>d.name).join(', '),()=>send('quit')); else send('quit');
}
function save(asNew) {
  const d=current;
  if(!d||d.edit.readOnly||d.saving!==null) return;
  const content=d.edit.value;
  if(encoder.encode(content).length>131072 || content.includes('\0')) return notice('Save requires UTF-8 text without NUL, up to 128 KiB.',true);
  d.saving=content; notice('Saving…'); send(asNew?'saveas':'save',d,content);
}
function output(title,text) {
  $('output').hidden=false; $('outtitle').textContent=title; $('details').textContent=text;
  $('details').scrollTop=0; $('jump').hidden=true;
}
function hideOutput() {
  $('output').hidden=true;
  if(dismissAction) {dismissAction();dismissAction=null}
  if(current)focusBody(current);
}
$('hide').onclick=hideOutput;
$('sidebar').onclick=()=>{$('nav').hidden=!$('nav').hidden};
$('theme').onclick=()=>document.documentElement.classList.toggle('dark');
$('add').onclick=()=>send('new');
$('open').onclick=()=>send('open');
$('save').onclick=()=>save(false);
$('saveas').onclick=()=>save(true);
$('check').onclick=()=>{
  if(!current||!codeMode(current)) return;
  if(dirty(current)||!current.path) return notice('Save this file before checking it.',true);
  hideOutput(); output('NIL compiler','Checking '+current.name+'…'); send('check');
};
$('atoma').onclick=()=>{
  const e=current?.edit; if(!e) return;
  const selection=window.getSelection();
  const text=current.reading?(current.reader.contains(selection.anchorNode)&&current.reader.contains(selection.focusNode)?selection.toString():''):e.value.slice(e.selectionStart,e.selectionEnd);
  hideOutput();
  if(!text) return output('Atoma · local Beholdd','Select a passage, then choose Atoma to explain it. Only the selection is sent.');
  if(encoder.encode(text).length>8192) return output('Atoma · local Beholdd','Select at most 8 KiB.');
  output('Atoma · local Beholdd','Requesting an explanation…');
  dismissAction=()=>send('cancel'); send('explain',current,text,String(++requestSerial));
};
function countMatches() {
  const s=$('query').value;
  $('matches').textContent=s?(current.edit.value.split(s).length-1)+' matches':'';
}
function find(back=false) {
  const e=current.edit, s=$('query').value;
  if(!s) return;
  const text=e.value;
  let i=back?(e.selectionStart?text.lastIndexOf(s,e.selectionStart-1):-1):text.indexOf(s,e.selectionEnd);
  if(i<0) i=back?text.lastIndexOf(s):text.indexOf(s);
  if(i<0) return;
  e.focus();e.setSelectionRange(i,i+s.length);
  e.scrollTop=Math.max(0,(text.slice(0,i).split('\n').length-4)*parseFloat(getComputedStyle(e).lineHeight));
  e.scrollLeft=Math.max(0,(i-text.lastIndexOf('\n',i-1)-5)*parseFloat(getComputedStyle(e).fontSize)*0.602);
}
$('find').onclick=()=>{if(current){activate(current);setReading(current,false);$('search').hidden=false;$('query').focus();$('query').select(); countMatches()}};
$('query').oninput=countMatches;
$('previous').onclick=()=>find(true); $('next').onclick=()=>find();
$('dismiss').onclick=()=>{$('search').hidden=true;current?.edit.focus()};
document.addEventListener('selectionchange',()=>{if(current) position(current)});
document.addEventListener('keydown',e=>{
  if(document.querySelector('dialog[open]')) return;
  if((e.ctrlKey||e.metaKey)&&e.altKey&&e.key.toLowerCase()==='p') {
    e.preventDefault(); chooseView('proof');return;
  }
  if(e.key==='Escape') {
    if(moving)cancelDrag();
    else if(fullCard)expandCard(false);
    else if(!$('search').hidden)$('dismiss').click();
    else if(!$('output').hidden)hideOutput();
    else if(stage)toggleStage(stage);
    return;
  }
  if((e.key==='Enter'&&e.target===$('query'))||e.key==='F3'){e.preventDefault();find(e.shiftKey);return}
  if(e.altKey&&['ArrowLeft','ArrowRight'].includes(e.key)) {e.preventDefault();goBack(e.key==='ArrowLeft'?-1:1);return}
  if(!(e.ctrlKey||e.metaKey)||e.altKey) return;
  const key=(e.shiftKey?'shift+':'')+e.key.toLowerCase();
  if(key==='shift+f'&&current){e.preventDefault();toggleStage(current);return}
  if(key==='e'&&current?.mode==='Markdown'){
    e.preventDefault();if(fullCard)expandCard(false);
    setReading(current,!current.reading);focusBody(current);return;
  }
  if(key==='l'&&deskView==='connect'&&connected&&!stage){
    e.preventDefault();$('nodeFilter').focus();$('nodeFilter').select();return;
  }
  if(key==='p'||key==='k'||key==='shift+k'){
    e.preventDefault();showFinder(key==='p'?'pages':key==='k'?'search':'backlinks');return;
  }
  const action={'shift+p':'plugins',g:'connect','shift+o':'book',n:'add',o:'open',s:'save','shift+s':'saveas',f:'find',b:'sidebar','shift+b':'check','shift+e':'atoma'}[key];
  if(action){e.preventDefault();$(action).click()}
  if(key==='w'&&current){e.preventDefault();closeTab(current)}
  if(key==='q'){e.preventDefault();quit()}
});
function receive(m) {
  const d=docs.get(m.id);
  switch(m.type) {
    case 'plugins': updatePlugins(m);break;
    case 'selected':case 'results': finderEvent(m);break;
    case 'graph': graphEvent(m);break;
    case 'reading':readNotes=true;break;
    case 'library':
      shelf=m;section='';$('filter').value='';sections();pageList();finderEvent(m);reloadLinks();
      if(shelf.partial)notice('Some items exceeded notebook limits.',true);
      break;
    case 'open': create(m); goHeading(current,m.heading); break;
    case 'pick': if(d){activate(d);goHeading(d,m.heading)} break;
    case 'index': if(d){d.rows=m.rows; d.partial=m.partial;navigation();finderEvent(m);deliverCard(d)} break;
    case 'saved':
      if(d && d.saving!==null){
        d.baseline=d.saving; d.saving=null; d.uncertain=false; d.draft=false;
        d.dirty=dirty(d);
        if(d.dirty) {m.rows=d.rows; m.partial=d.partial}
        const renamed=d.path!==m.path;
        Object.assign(d,m);
        if(renamed&&deskView==='connect')reloadLinks();
        d.edit.setAttribute('aria-label',m.name);d.page.classList.toggle('prose',!codeMode(d));
        d.bar.firstChild.replaceWith(glyph(codeMode(d)?'code':'file'));
        setReading(d,d.reading);draw(d);refresh();deliverCard(d);notice(d.dirty?'Saved · newer changes remain':'Saved '+d.name);
      }break;
    case 'cancelled': if(d)d.saving=null;notice('Cancelled');break;
    case 'error':
      if(d&&m.save){d.saving=null;if(m.uncertain){d.uncertain=true;refresh()}}
      notice(m.message,true);break;
    case 'report':
      output('NIL compiler · '+(d?.name||'Check'),m.message);
      if(d && !d.edit.readOnly && m.line>0) {
        $('jump').hidden=false; $('jump').onclick=()=>{if(docs.has(d.id))jump(d,m.line)};
      }break;
    case 'answer': if(dismissAction && m.request===String(requestSerial)){output('Atoma · local Beholdd',m.message);dismissAction=null}break;
    case 'quit': quit();break;
  }
  return true;
}
