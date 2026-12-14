// Drawings live beside the valley slots. Only placed blocks become world
// edits, so one sketch can be used with different seeds and inventories.
import { icon } from "./icons.js";
import { miniature } from "./plans.js";

const key=i=>"duskvale.v1.drawing."+i;
const temporary=new Map();
const slots=8;

function read(index) {
  if (temporary.has(index)) return temporary.get(index);
  try { return localStorage.getItem(key(index)); }
  catch { return null; }
}

export function shelf(engine) {
  return Array.from({length:slots},(_,index)=>{
    const raw=read(index);
    if (raw===null) return null;
    try {
      if (raw.length>640) return {index};
      const bytes=Uint8Array.from(atob(raw),c=>c.charCodeAt(0));
      const model=engine.sketchInfo(bytes);
      if (model) return {index,bytes,model};
    } catch {}
    // Reserve a damaged slot until the player chooses to remove it.
    return {index};
  });
}

export function saveSheet(index,bytes) {
  const data=btoa(String.fromCharCode(...bytes));
  try {
    localStorage.setItem(key(index),data);
    temporary.delete(index);
    return true;
  } catch {
    temporary.set(index,data);
    return false;
  }
}

export function removeSheet(index) {
  try { localStorage.removeItem(key(index)); }
  catch { return temporary.delete(index); }
  temporary.delete(index);
  return true;
}

export function downloadSheet(engine,name) {
  const anchor=document.createElement("a");
  anchor.href=URL.createObjectURL(new Blob([engine.sketchFile()],{type:"application/octet-stream"}));
  anchor.download=name.replace(/[^\p{L}\p{N} _-]+/gu,"").trim().slice(0,48)||"Duskvale";
  anchor.download+=".vplan";
  anchor.click();
  setTimeout(()=>URL.revokeObjectURL(anchor.href),30000);
}

export function modelView(model,turn=0) {
  if (!model.count) return '<span class="empty-model">'+icon("cube")+'Draw a block to begin</span>';
  const {grid,side}=model;
  const cells=new Float32Array(model.count*4);
  let at=0;
  for(let i=0;i<grid.length;i++){
    if (!grid[i]) continue;
    let x=i%side, z=Math.floor(i/side)%side;
    for(let r=0;r<turn;r++) [x,z]=[-z,x];
    cells.set([x,Math.floor(i/(side*side)),z,grid[i]],at);
    at+=4;
  }
  return miniature(cells);
}

export const safe = s => s.replace(/[&<>"']/g,c=>({
  "&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&#39;"
})[c]);

export function tool(id,label,symbol,index="",caption=false) {
  return '<button data-draw="'+id+'" data-index="'+index+'" title="'+label+'" aria-label="'+label+'">'+
    icon(symbol)+(caption?label:"")+'</button>';
}

export function listSheets(entries,specs,state) {
  const saved=entries.filter(Boolean);
  const occupied=saved.length===slots;
  const held=occupied?"disabled":"";
  const myPlans=saved.map(({index,model})=>{
    const name=model?safe(model.name):"Damaged drawing";
    const label=temporary.has(index)?"This tab only":model?
      model.count+(model.count===1?" block":" blocks"):"Unable to open";
    const image=model?modelView(model):icon("lock");
    return '<div class="shelf-item">'+
      '<button data-draw="load" data-index="'+index+'" '+(model?"":"disabled")+'>'+
      '<span class="small-model">'+image+'</span><span><b>'+name+'</b><small>'+label+
      '</small></span></button>'+tool("remove","Remove "+name,"remove",index)+'</div>';
  }).join("");
  const lit=state.sites.filter((_,i)=>state.signals & (1<<i)).length;
  const starts=specs.map(spec=>{
    const locked=!state.creative && lit<spec.towers;
    const note=locked?icon("locked")+" Light "+spec.towers+(spec.towers===1?" tower":" towers"):spec.name;
    return '<button data-draw="template" data-index="'+spec.id+'" title="'+spec.name+'" '+
      (locked?"disabled":held)+'><span class="small-model">'+spec.illustration+'</span>'+
      '<span>'+note+'</span></button>';
  }).join("");
  return '<div class="shelf-body"><header><div><h2 id="drawing-title">Drafting bench</h2>'+
    '<p>Draw a structure once. Build it in any valley.</p></div>'+
    tool("back","Back to plans","close")+'</header>'+
    '<div class="shelf-start">'+
    '<button class="gold" data-draw="new" '+held+'>'+icon("plus")+'Blank sheet</button>'+
    '<button data-draw="trace" '+held+'>'+icon("cube")+'Trace a build</button>'+
    '<button data-draw="import" '+held+'>'+icon("upload")+'Open .vplan</button>'+
    '</div><p id="sheet-notice" role="status">'+(occupied?"The shelf is full. Download a plan before removing it to make room.":
      "To trace, aim at one of your placed blocks before opening Plans.")+'</p>'+
    '<h3>My drawings <span>'+saved.length+' / '+slots+'</span></h3>'+
    (myPlans?'<div class="my-sheets">'+myPlans+'</div>':'<p>Your first drawing will appear here.</p>')+
    '<h3>Start from a plan</h3><div class="starter-sheets">'+starts+'</div></div>';
}
