// Copyright (C) MMVIII - MMXXVII Execute Software.  All rights reserved.
// SPDX-License-Identifier: MIT

// These local projections never grant a plugin or another package access
// to a buffer. The Ny host verifies both routes against the DAK manifest.
let deskView='write', fullCard=false, connected=false, fraction=44;
const widths={proof:56,connect:43};
const split=$('divider'), companion=$('companion'), workspace=$('workspace');
const preview=$('preview'), network=$('network');
let graphToken=0, graphBusy=false, graphPartial=false, graphFrame=0;
const closedLinks=new Map();
let activePreview=null;
function syncLayout(){
  workspace.classList.toggle('vertical',workspace.clientWidth<640);
  const paired=deskView!=='write'&&!stage;
  workspace.classList.toggle('paired',paired);
  companion.hidden=!paired;
  field.hidden=paired&&fullCard;
  split.hidden=!paired||fullCard;
  split.setAttribute('aria-valuenow',String(Math.round(fraction)));
  split.setAttribute('aria-orientation',workspace.clientWidth<640?'horizontal':'vertical');
  workspace.style.setProperty('--fraction',fraction+'%');
}
function expandCard(on){
  fullCard=on;
  $('enlarge').title=on?'Show both cards':'Expand card';
  $('enlarge').setAttribute('aria-label',$('enlarge').title);
  syncLayout();refreshDesk();
}
function resizeCards(value){
  fraction=clamp(value,24,75);widths[deskView]=fraction;syncLayout();
}
split.onpointerdown=e=>{if(e.button===0){e.preventDefault();split.setPointerCapture(e.pointerId)}};
split.onpointermove=e=>{
  if(!split.hasPointerCapture(e.pointerId))return;
  const r=workspace.getBoundingClientRect();
  resizeCards(100*(r.width<640?(e.clientY-r.y)/r.height:(e.clientX-r.x)/r.width));
};
split.onkeydown=e=>{
  if(!e.key.startsWith('Arrow'))return;
  e.preventDefault();
  resizeCards(fraction+(['ArrowUp','ArrowLeft'].includes(e.key)?-3:3));
};
split.ondblclick=()=>resizeCards(44);
function linkState(on){
  connected=on;
  const connect=$('toggleWire');
  connect.replaceChildren(glyph(on?'bond':'cut'));
  connect.title=on?'Disconnect this input':'Connect to the current editor';
  connect.setAttribute('aria-label',connect.title);
  connect.setAttribute('aria-pressed',String(on));
  workspace.classList.toggle('linked',on);
  preview.hidden=true;$('neuron').hidden=true;
  preview.replaceChildren();activePreview=null;
  $('offline').hidden=on;
  $('offline').textContent='Input disconnected. Use the link button to reconnect.';
  $('wire').textContent=on?(deskView==='proof'?'Draft → Preview':'Links → Map'):'Disconnected';
  reloadLinks();
  deliverCard(current);
}
function chooseView(view){
  if(!current)return;
  if(stage)toggleStage(stage);
  cancelDrag();
  deskView=view;fraction=widths[view]||44;
  for(const id of ['write','proof','connect'])$(id).setAttribute('aria-pressed',String(view===id));
  $('auxTitle').textContent=view==='proof'?'Preview':'Neuron';
  current.folded=false;
  if(view==='proof'&&current.reading)setReading(current,false);
  if(view==='connect'){$('nodeFilter').value='';nearby=false;$('nearby').setAttribute('aria-pressed','false')}
  expandCard(false);
  linkState(view!=='write');
  if(view==='write'&&automatic)arrange();
  focusBody(current);
}
for(const id of ['write','proof','connect'])$(id).onclick=()=>chooseView(id);
$('toggleWire').onclick=()=>linkState(!connected);
$('unmount').append(glyph('close'));$('unmount').onclick=()=>chooseView('write');
$('enlarge').append(glyph('expand'));$('enlarge').onclick=()=>expandCard(!fullCard);
$('reloadGraph').append(glyph('rescan'));
$('reloadGraph').onclick=()=>shelf.dir?send('rescan'):reloadLinks();
$('allBacks').append(glyph('find'));
function pageRemoved(d){
  // A closed draft can no longer supply the map. Re-read the on-disk links.
  if(deskView==='connect'&&connected&&d.mode==='Markdown')reloadLinks();
}
function deliverCard(d){
  if(!connected||!d)return;
  if(deskView==='connect'){
    $('neuron').hidden=false;
    queueGraph();return;
  }
  if(d!==current||deskView!=='proof')return;
  const text=d.edit.value;
  const error=d.edit.readOnly?'Choose an editable text file to preview.':
    encoder.encode(text).length>65536?'This draft exceeds the 64 KiB preview port.':'';
  $('offline').textContent=error; $('offline').hidden=!error;
  preview.hidden=!!error;
  if(error){preview.replaceChildren();activePreview=null;return}
  const top=activePreview===d?preview.scrollTop:0;
  // A read-only projection keeps checkbox edits on the original document.
  renderNote({...d,reader:preview,edit:{value:text,readOnly:true}});
  activePreview=d;preview.scrollTop=top;
  preview.ondblclick=e=>{
    if(e.target.closest('a,button,input'))return;
    const line=Number(e.target.closest('[data-line]')?.dataset.line);
    if(!line)return;
    expandCard(false);setReading(current,false);jump(current,line);
  };
}

// A scan only reads unopened Markdown pages in the admitted notebook.
// Open pages always override these cached destinations with their live index.
function reloadLinks(){
  if(graphBusy)send('stop-graph');
  graphToken++;graphBusy=false;graphPartial=false;closedLinks.clear();positions.clear();drawn=[];topology='';dragNode=null;
  network.replaceChildren();
  if(deskView!=='connect'||!connected)return;
  graphBusy=!!shelf.items.length;
  if(graphBusy)send('graph',current,'',String(graphToken));
  fitNetwork();queueGraph();
}
function graphEvent(m){
  if(!connected||deskView!=='connect'||m.request!==String(graphToken))return;
  for(const item of m.items)closedLinks.set(item.id,item.links);
  graphBusy=!m.done;graphPartial=m.partial;
  queueGraph();
}
function queueGraph(){
  if(graphFrame)return;
  graphFrame=requestAnimationFrame(()=>{
    graphFrame=0;
    if(connected&&deskView==='connect')drawNetwork();
  });
}
const positions=new Map();
let nearby=false, scale=1, offsetX=0, offsetY=0, drawn=[], graphSize=620;
const svgNS='http://www.w3.org/2000/svg';
function shape(type,attrs,parent){
  const el=document.createElementNS(svgNS,type);
  for(const [key,value] of Object.entries(attrs))el.setAttribute(key,String(value));
  parent.append(el);return el;
}
function graphData(){
  const nodes=new Map(), edges=new Map();
  const pathOf=item=>(item.dir.endsWith('/')?item.dir:item.dir+'/')+item.name;
  function add(item,d,links){
    if(item.mode!=='Markdown')return;
    const key=pathOf(item);
    const n={key,item,d,links,label:noteKey(item.name),neighbors:new Set(),edges:[]};
    nodes.set(key,n);
  }
  for(const item of shelf.items)add(item,null,closedLinks.get(item.id)||[]);
  for(const d of docs.values())add(d,d,d.rows.map(r=>r[2]).filter(Boolean));
  let skipped=false;
  for(const n of nodes.values()){
    for(const raw of n.links){
      const dest=raw.split('#')[0].trim();
      if(!dest||/[\\/:]/.test(dest)||dest.startsWith('.'))continue;
      const name=/\.(md|markdown)$/i.test(dest)?dest:dest+'.md';
      const other=nodes.get(pathOf({dir:n.item.dir,name}));
      if(!other||other===n)continue;
      const pair=[n.key,other.key].sort().join('\0');
      if(edges.has(pair)){
        const e=edges.get(pair);if(e.a===other)e.both=true;
        continue;
      }
      if(edges.size>=1600){skipped=true;continue}
      n.neighbors.add(other);other.neighbors.add(n);
      edges.set(pair,{a:n,b:other,both:false});
    }
  }
  const focus=current?[...nodes.values()].find(n=>n.d===current):null;
  const visible=[...nodes.values()].filter(n=>!nearby||n===focus||focus?.neighbors.has(n));
  const chosen=new Set(visible);
  return {nodes:visible,edges:[...edges.values()].filter(e=>chosen.has(e.a)&&chosen.has(e.b)),focus,skipped};
}
// Deterministic spring layout. Only recompute when topology changes. A
// dragged note stays pinned as new link batches arrive.
let topology='';
function layoutNetwork(nodes,edges){
  const key=JSON.stringify([nodes.map(n=>n.key),edges.map(e=>[e.a.key,e.b.key])]);
  graphSize=Math.max(590,Math.sqrt(nodes.length)*178);
  const sorted=[...nodes].sort((a,b)=>b.neighbors.size-a.neighbors.size||a.key.localeCompare(b.key));
  sorted.forEach((n,i)=>{
    const radius=Math.sqrt(i)*90, angle=i*2.39996;
    n.pos=positions.get(n.key)||{x:radius*Math.cos(angle),y:radius*Math.sin(angle)};
    positions.set(n.key,n.pos);
  });
  if(topology===key)return;
  topology=key;
  const count=nodes.length, iterations=count>64?9:55;
  for(let k=0;k<iterations;k++){
    for(const n of nodes){n.dx=-n.pos.x*.035;n.dy=-n.pos.y*.035}
    for(let i=0;i<count;i++)for(let j=i+1;j<count;j++){
      const a=nodes[i],b=nodes[j];
      const x=a.pos.x-b.pos.x||.1, y=a.pos.y-b.pos.y||.2;
      const dist=x*x+y*y*1.18;
      if(dist>98000)continue;
      const force=155000/Math.pow(dist+200,1.5);
      a.dx+=x*force;b.dx-=x*force;a.dy+=y*force;b.dy-=y*force;
    }
    for(const {a,b} of edges){
      const x=a.pos.x-b.pos.x,y=a.pos.y-b.pos.y;
      const pull=.075*(1-174/Math.max(1,Math.hypot(x,y)));
      a.dx-=x*pull;b.dx+=x*pull;a.dy-=y*pull;b.dy+=y*pull;
    }
    for(const n of nodes){
      if(n.pos.fixed)continue;
      const edge=graphSize/2;
      n.pos.x=clamp(n.pos.x+clamp(n.dx,-16,16),-edge+76,edge-76);
      n.pos.y=clamp(n.pos.y+clamp(n.dy,-16,16),-edge+44,edge-44);
    }
  }
}
function camera(){
  const w=graphSize/scale, ratio=network.clientHeight/Math.max(1,network.clientWidth);
  const h=w*ratio;
  network.setAttribute('viewBox',[offsetX-w/2,offsetY-h/2,w,h].join(' '));
}
function fitNetwork(){
  scale=1;offsetX=offsetY=0;
  if(drawn.length){
    const xs=drawn.map(n=>n.pos.x),ys=drawn.map(n=>n.pos.y);
    offsetX=(Math.min(...xs)+Math.max(...xs))/2;
    offsetY=(Math.min(...ys)+Math.max(...ys))/2;
    const xSpan=Math.max(...xs)-Math.min(...xs)+196,ySpan=Math.max(...ys)-Math.min(...ys)+125;
    scale=Math.min(1.24,graphSize/xSpan,graphSize*network.clientHeight/Math.max(1,network.clientWidth)/ySpan);
  }
  camera();
}
function zoom(factor){
  scale=clamp(scale*factor,.18,Math.max(4,graphSize/120));camera();
}
$('zoomIn').onclick=()=>zoom(1.25);$('zoomOut').onclick=()=>zoom(.8);
$('fitGraph').onclick=fitNetwork;
network.onwheel=e=>{e.preventDefault();zoom(e.deltaY<0?1.12:1/1.12)};
new ResizeObserver(()=>{if(network.clientWidth)fitNetwork()}).observe(network);
function openNode(n){
  if(!n){notice('No matching note on the graph.',true);return}
  if(fullCard)expandCard(false);
  if(n.d)activate(n.d);else send('choice',current,n.item.id);
}
function redrawNode(n){
  n.el.setAttribute('transform','translate('+n.pos.x+' '+n.pos.y+')');
  for(const e of n.edges){
    const a=e.a.pos,b=e.b.pos,x=b.x-a.x,y=b.y-a.y;
    const norm=Math.max(.001,Math.hypot(x,y));
    const from=(e.a.radius+4)/norm,to=(e.b.radius+4)/norm;
    e.line.setAttribute('x1',a.x+x*from);e.line.setAttribute('y1',a.y+y*from);
    e.line.setAttribute('x2',b.x-x*to);e.line.setAttribute('y2',b.y-y*to);
  }
}
function emphasize(n){
  const term=$('nodeFilter').value.trim().toLowerCase();
  for(const other of drawn){
    const match=!!term&&other.label.toLowerCase().includes(term);
    other.el.classList.toggle('match',match||n===other);
    other.el.classList.toggle('faint',n?n!==other&&!n.neighbors.has(other):!!term&&!match);
    for(const edge of other.edges)edge.line.classList.toggle('hot',!!n&&(edge.a===n||edge.b===n));
  }
  $('nodeHint').textContent=n?n.item.name+' · '+n.neighbors.size+' connected':term?'Enter to open':'Drag to move · Scroll to zoom';
}
$('nodeFilter').oninput=()=>emphasize(null);
$('nodeFilter').onkeydown=e=>{
  if(e.key==='Enter')openNode(drawn.find(n=>n.label.toLowerCase().includes(e.target.value.toLowerCase().trim())));
};
$('nearby').onclick=()=>{
  nearby=!nearby;$('nearby').setAttribute('aria-pressed',String(nearby));topology='';queueGraph();
};
let dragNode=null, graphDeferred=false;
network.onpointerdown=e=>{
  if(e.button!==0)return;
  const hit=e.target.closest('[data-node]');
  const n=hit?drawn[Number(hit.dataset.node)]:null;
  dragNode={n,x:e.clientX,y:e.clientY,ox:n?n.pos.x:offsetX,oy:n?n.pos.y:offsetY,moved:false};
  network.setPointerCapture(e.pointerId);e.preventDefault();
};
network.onpointermove=e=>{
  const start=dragNode;if(!start)return;
  const dx=e.clientX-start.x,dy=e.clientY-start.y;
  if(!start.moved&&Math.hypot(dx,dy)<4)return;
  start.moved=true;
  const ratio=graphSize/scale/Math.max(1,network.clientWidth);
  if(start.n){
    Object.assign(start.n.pos,{x:start.ox+dx*ratio,y:start.oy+dy*ratio,fixed:true});
    redrawNode(start.n);
  }else{offsetX=start.ox-dx*ratio;offsetY=start.oy-dy*ratio;camera()}
};
network.onpointerup=()=>{
  const start=dragNode;dragNode=null;
  if(graphDeferred)queueGraph();
  if(start?.n&&!start.moved)openNode(start.n);
};
network.onpointercancel=()=>{dragNode=null;if(graphDeferred)queueGraph()};
function drawNetwork(){
  if(dragNode){graphDeferred=true;return}
  graphDeferred=false;
  const {nodes,edges,focus,skipped}=graphData();
  const old=topology;layoutNetwork(nodes,edges);
  drawn=nodes;network.replaceChildren();dragNode=null;
  const defs=shape('defs',{},network);
  const arrow=shape('marker',{id:'arrow',markerWidth:6,markerHeight:6,refX:5,refY:3,orient:'auto-start-reverse'},defs);
  shape('path',{d:'M0 0L6 3 0 6z'},arrow);
  for(const e of edges){
    e.line=shape('line',{'marker-end':'url(#arrow)'},network);
    if(e.both)e.line.setAttribute('marker-start','url(#arrow)');
    e.a.edges.push(e);e.b.edges.push(e);
  }
  const many=nodes.length>45;
  for(const [index,n] of nodes.entries()){
    n.radius=7+Math.min(8,n.neighbors.size*1.8);
    const g=n.el=shape('g',{'data-node':index,tabindex:0,role:'button','aria-label':n.item.name},network);
    g.classList.toggle('here',n===focus);g.classList.toggle('on-desk',!!n.d);
    g.classList.toggle('dense',many&&!n.d);
    shape('title',{},g).textContent=n.item.dir+'/'+n.item.name;
    shape('circle',{r:n.radius+7,class:'ring'},g);
    shape('circle',{r:n.radius,class:'dot'},g);
    const label=shape('text',{y:n.radius+23,'text-anchor':'middle'},g);
    label.textContent=n.label.length>22?n.label.slice(0,21)+'…':n.label;
    g.onpointerenter=g.onfocus=()=>emphasize(n);
    g.onpointerleave=g.onblur=()=>emphasize(null);
    g.onkeydown=e=>{if(e.key==='Enter'||e.key===' '){e.preventDefault();openNode(n)}};
  }
  for(const n of nodes)redrawNode(n);
  if(old!==topology)fitNetwork();else camera();
  emphasize(null);
  $('nearby').disabled=!focus&&!nearby;
  $('noNodes').hidden=!!nodes.length;
  $('noNodes').textContent=nearby?'Choose a Markdown note or turn off Nearby.':'Open a Markdown file or notebook to map its links.';
  const limited=graphPartial||skipped||nodes.some(n=>n.d?.partial);
  $('tally').textContent=nodes.length+(nodes.length===1?' note':' notes')+' · '+edges.length+(edges.length===1?' link':' links')
    +(graphBusy?' · Scanning…':limited?' · Partial':'');
}
