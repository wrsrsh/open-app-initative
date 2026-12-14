// Each brush gesture crosses the Wasm boundary once. While a finger is
// moving, the colored squares are a preview until the full stroke fits.
import { colors, names } from "./engine.js";
import { icon, cube } from "./icons.js";
import { modelView, tool } from "./sketches.js";

const $=id=>document.getElementById(id);
const brushes=[
  ["Draw","edit"],["Fill","bucket"],["Erase","erase"]
];
const materials=[7,4,3,8,9,11,14,15,6,10,1,2,5,13,12];
const marks=["","So","Lo","Sh","Fi","Bo","Sa","Pl","Sk","La","Am","Ti","Sn","Ma","Ch","Ba"];
const directions={up:[0,-1],down:[0,1],left:[-1,0],right:[1,0]};
const tileName=(i,side)=>String.fromCharCode(65+i%side)+(Math.floor(i/side)+1);

function board(side) {
  const tools=brushes.map(([name,symbol],i)=>tool("brush",name,symbol,i,true)).join("");
  const marks=Array.from({length:side*side},(_,i)=>
    '<button type="button" tabindex="-1" data-tile="'+i+'"></button>'
  ).join("");
  const levels=Array.from({length:side},(_,i)=>
    '<button data-draw="level" data-index="'+i+'" aria-label="Layer '+(i+1)+'">'+(i+1)+'</button>'
  ).join("");
  return '<section class="work-grid"><div class="draw-tools">'+tools+
    '<div class="grow"></div>'+tool("undo","Undo","undo")+tool("redo","Redo","redo")+'</div>'+
    '<div class="layer-nav" role="group" aria-label="Layer"><span>Layer</span>'+levels+'</div>'+
    '<div id="square-board" role="group" aria-label="Drawing grid">'+marks+'</div>'+
    '<div class="layer-tools">'+tool("repeat","Copy below","duplicate","",true)+
    tool("turn","Rotate layer","turn")+tool("mirror","Flip layer","mirror")+
    tool("clear","Clear layer","remove")+'</div></section>';
}

export function workspace(model) {
  return '<div class="draft-editor"><header>'+
    tool("back","My drawings","arrow")+
    '<input type="text" autocomplete="off" spellcheck="false" id="drawing-title" aria-label="Drawing name" maxlength="48">'+
    tool("copy","Make a copy","duplicate")+tool("download","Download .vplan","download")+
    tool("help","Drawing controls","guide")+'</header>'+
    board(model.side)+
    '<div class="model-panel"><div id="scale-model"></div>'+tool("spin","Turn model","orbit")+'</div>'+
    '<div class="paint-box"><div><b id="ink-name"></b><span id="stock"></span></div>'+
    '<div id="materials" role="group" aria-label="Materials">'+materials.map(b=>
      '<button data-draw="ink" data-index="'+b+'" title="'+names[b]+'" aria-label="'+names[b]+'">'+cube(b)+'</button>'
    ).join("")+'</div></div>'+
    '<div class="draft-actions"><div><b id="amount" aria-live="polite" aria-atomic="true"></b><span id="storage-note"></span></div>'+
    '<button class="gold" data-draw="try">'+icon("plans")+'Preview</button></div>'+
    '<p id="sheet-notice" role="status"></p></div>';
}

export function drawingGrid(room,apply) {
  let model, state, turn=0, level=0, ink=7, brush=0, cursor=24, stroke;
  const target=id=>room.querySelector('[data-draw="'+id+'"]');
  function enable(id,on) { target(id).disabled=!on; }
  function swatch(i,button,b,ghost,active) {
    const fill=colors[b || ghost];
    button.style.setProperty("--pigment",fill);
    button.dataset.paint=b?"ink":ghost?"below":"empty";
    button.dataset.mark=marks[b];
    const base=level===0 && model.pivot===i;
    button.classList.toggle("pivot",base);
    button.tabIndex=i===cursor?0:-1;
    const label=tileName(i,model.side)+" · "+(b?names[b]:"Empty")+
      (active?" · Drawing":!b&&ghost?" · "+names[ghost]+" below":"")+(base?" · Base":"");
    button.title=label;
    button.setAttribute("aria-label",label);
  }
  function tiles() {
    const slice=model.side**2, start=level*slice;
    const squares=$("square-board").children;
    for (let i=0;i<slice;i++) {
      const live=stroke?.cells.has(i);
      const current=live?stroke.color:model.grid[start+i];
      swatch(i,squares[i],current,model.grid[start+i-slice]||0,live);
    }
  }
  function instruction() {
    if(!model.count) return "Choose a material and draw on layer 1.";
    if(model.pivot<0) return "Add a block on layer 1 to stand on the ground.";
    const missing=model.cost.some(([b,n])=>state.items[b]<n);
    if(!state.creative && missing) return "Preview shows which materials you still need.";
    return level===0?"The gold dot marks the base.":"Faint squares show the layer below.";
  }
  function refresh(next,storage,notice="") {
    stroke=null;
    model=next;
    const n=model.side**2;
    for (const b of room.querySelectorAll("[data-draw=level]")) {
      const id=Number(b.dataset.index);
      const present=model.grid.subarray(id*n,(id+1)*n).some(Boolean);
      b.classList.toggle("has-blocks",present);
      b.setAttribute("aria-pressed",String(level===id));
      b.setAttribute("aria-label","Layer "+(id+1)+(present?"":" · empty"));
    }
    for(const [key,index] of [["brush",brush],["ink",ink]]) {
      for (const b of room.querySelectorAll('[data-draw="'+key+'"]')) {
        b.setAttribute("aria-pressed",String(Number(b.dataset.index)===index));
      }
    }
    enable("undo",model.undo>0);
    enable("redo",model.redo>0);
    enable("try",model.pivot>=0);
    enable("repeat",level>0);
    enable("clear",model.grid.subarray(level*n,(level+1)*n).some(Boolean));
    $("ink-name").textContent=names[ink];
    const used=model.cost.find(([b])=>b===ink)?.[1]||0;
    $("stock").textContent=state.creative?"Unlimited":used+" used · "+state.items[ink]+" in bag";
    $("stock").classList.toggle("lacking",!state.creative&&used>state.items[ink]);
    $("amount").textContent=model.count+" / "+model.limit+" blocks";
    if(storage!==undefined){
      $("storage-note").textContent=storage?"Saved":"This tab only";
      $("storage-note").classList.toggle("lacking",!storage);
    }
    $("scale-model").innerHTML=modelView(model,turn);
    $("sheet-notice").classList.remove("notice");
    $("sheet-notice").textContent=notice||instruction();
    tiles();
  }
  function start(next,current,saved,reset) {
    if(reset){
      level=brush=turn=0;
      cursor=24;
      ink=7;
    }
    state=current;
    $("drawing-title").value=next.name;
    refresh(next,saved);
  }

  function applyCells(cells,color) {
    // The 49 squares span two 32-bit words. A drag can cross the boundary.
    let lo=0,hi=0;
    for(const i of cells) {
      if(i<32) lo|=1<<i;
      else hi|=1<<(i-32);
    }
    apply(0,level,color,lo,hi);
  }
  function dab(erase=false) {
    if(!erase && brush===1) return apply(1,level,ink,cursor,0);
    applyCells([cursor],erase||brush===2?0:ink);
  }
  function sample(i) {
    if(!Number.isInteger(i)||i<0||i>=model.side**2) return;
    const n=model.side;
    const x=cursor%n, y=Math.floor(cursor/n);
    const dx=(i%n)-x, dy=Math.floor(i/n)-y;
    const steps=Math.max(Math.abs(dx),Math.abs(dy),1);
    for(let t=1;t<=steps;t++){
      const cx=x+Math.round(dx*t/steps), cy=y+Math.round(dy*t/steps);
      stroke.cells.add(cy*n+cx);
    }
    cursor=i;
  }
  room.addEventListener("contextmenu",event=>{
    if(event.target.closest("[data-tile]"))event.preventDefault();
  });
  room.addEventListener("pointerdown",event=>{
    const tile=event.target.closest("[data-tile]");
    if(!tile||stroke||event.button===1)return;
    event.preventDefault();
    cursor=Number(tile.dataset.tile);
    tile.focus({preventScroll:true});
    tile.setPointerCapture(event.pointerId);
    stroke={id:event.pointerId,cells:new Set([cursor]),bucket:brush===1&&event.button===0,
      color:event.button===2||brush===2?0:ink};
    tiles();
  });
  room.addEventListener("pointermove",event=>{
    if(stroke?.id!==event.pointerId||stroke.bucket)return;
    const square=document.elementFromPoint(event.clientX,event.clientY)?.closest("[data-tile]");
    if(!square)return;
    const i=Number(square.dataset.tile);
    if(i!==cursor){
      sample(i);
      tiles();
    }
  });
  room.addEventListener("pointerup",event=>{
    if(stroke?.id!==event.pointerId)return;
    const {cells,bucket,color}=stroke;
    stroke=null;
    $("square-board").children[cursor].focus({preventScroll:true});
    if(bucket)dab();
    else applyCells(cells,color);
  });
  function cancel(event) {
    if(!stroke || (event?.pointerId!=null && event.pointerId!==stroke.id))return;
    stroke=null;
    if($("square-board"))tiles();
  }
  room.addEventListener("lostpointercapture",cancel);
  room.addEventListener("pointercancel",cancel);
  window.addEventListener("blur",cancel);
  room.addEventListener("click",event=>{
    const tile=event.target.closest("[data-tile]");
    if(tile&&event.detail===0){
      cursor=Number(tile.dataset.tile);
      dab();
    }
  });

  function setBrush(id) { brush=id; refresh(model); }
  function setInk(b) { ink=b; if(brush===2)brush=0; refresh(model); }
  function changeLevel(n) {
    level=Math.min(model.side-1,Math.max(0,n));
    refresh(model);
  }
  function act(kind,index) {
    if(stroke) return;
    if(kind==="level") changeLevel(index);
    if(kind==="ink") setInk(index);
    if(kind==="brush") setBrush(index);
    if(kind==="spin") {
      turn=(turn+1)%4;
      $("scale-model").innerHTML=modelView(model,turn);
    }
    const mode=["","","repeat","turn","mirror","clear","undo","redo"].indexOf(kind);
    if(mode>=2)apply(mode,level,0,0,0);
  }
  function focus() { $("square-board").children[cursor].focus(); }
  function move(direction) {
    const [dx,dy]=directions[direction];
    const n=model.side, bound=v=>Math.min(n-1,Math.max(0,v));
    cursor=bound(cursor%n+dx)+bound(Math.floor(cursor/n)+dy)*n;
    tiles();
    focus();
  }
  function key(event) {
    const node=event.target;
    if(node.matches("input")) {
      if (event.key==="Escape") { event.preventDefault(); node.value=model.name; focus(); }
      if (event.key==="Enter") { event.preventDefault(); node.blur(); focus(); }
      return;
    }
    if(event.altKey || stroke)return;
    const k=event.code;
    if(event.ctrlKey||event.metaKey) {
      if(k!=="KeyZ"&&k!=="KeyY")return;
      event.preventDefault();
      return act(k==="KeyY"||event.shiftKey?"redo":"undo");
    }
    const direction=k.startsWith("Arrow")?k.slice(5).toLowerCase():"";
    if(direction && node.matches("[data-tile]")) {
      event.preventDefault();
      return move(direction);
    }
    if(event.repeat)return;
    if(k==="KeyQ"||k==="KeyE") changeLevel(level+(k==="KeyQ"?-1:1));
    else if(k==="KeyF") setBrush(1);
    else if(k==="KeyD") setBrush(0);
    else if(k==="KeyX") setBrush(2);
    else if(k==="KeyG") focus();
    else return;
    event.preventDefault();
  }
  function control(p) {
    if(stroke)return;
    if(p.pressed(8)||p.pressed(10))return act(p.pressed(10)?"redo":"undo");
    if(p.pressed(4)||p.pressed(5))return changeLevel(level+(p.pressed(4)?-1:1));
    if(p.pressed(6)||p.pressed(7)){
      const i=materials.indexOf(ink)+(p.pressed(6)?-1:1);
      return setInk(materials[(i+materials.length)%materials.length]);
    }
    if(p.pressed(0))return dab();
    if(p.pressed(2))return dab(true);
    if(p.direction)move(p.direction);
  }
  return {start,refresh,act,key,control,focus,cancel};
}
