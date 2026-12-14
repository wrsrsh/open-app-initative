import { ink, paints, kinds, themes, errors } from "./engine.js";
import { icon, stamp, kitColors, button, esc } from "./art.js";
import { camera, add, mul } from "./view.js";

const $ = id => document.getElementById(id);
const modes = ["select","place","pan","orbit","erase"];
const titles = ["Select and move","Place","Pan","Orbit","Erase"];
const about = [
  "A stable landing pad.", "Launch higher on contact.", "Slides two units each way. Rotate to change its path.",
  "Racers must land here in flag order.", "Tears away after a short wait, then returns.",
  "Catch the updraft for a high jump.", "A quick push along the arrows.",
  "The run starts here.", "Visit all flags before landing here."
];
const clamp=(n,a,b)=>Math.min(b,Math.max(a,n));
const part = (key,title,val,min,max) => '<div class="line"><label>'+title+'</label><div class="adjust">'+
  '<button data-act="dimension" data-v="'+key+'-" aria-label="Decrease '+title+'" '+(val<=min?"disabled":"")+'>'+icon("minus")+'</button>'+
  '<b>'+(key==="h"?val/2:val)+'</b><button data-act="dimension" data-v="'+key+'+" aria-label="Increase '+
  title+'" '+(val>=max?"disabled":"")+'>'+icon("plus")+'</button></div></div>';

// Only the brush and camera live in JavaScript. Picking, validation, history,
// platform changes and serialization use the same Rust document as play.
export function createEditor(engine, canvas, api) {
  let tool="select", drag=null, plane=0;
  let brush={kind:0,x:0,h:0,z:0,w:4,d:4,ink:1,turn:0,ribbon:false};
  let rig;
  const frame=()=>camera(rig,canvas.clientWidth/canvas.clientHeight);
  const enabled=()=>api.active() && api.state().mode===2;
  const selection=()=>api.pads()[api.state().selected];
  function fit(){
    const pads=api.pads();
    const xs=pads.flatMap(p=>[p.x-p.w/2,p.x+p.w/2]);
    const zs=pads.flatMap(p=>[p.z-p.d/2,p.z+p.d/2]);
    const ys=pads.map(p=>p.h/2);
    const mid=a=>(Math.min(...a)+Math.max(...a))/2;
    const span=a=>Math.max(...a)-Math.min(...a);
    const aspect=canvas.clientWidth/canvas.clientHeight;
    const width=span(xs)+span(zs)*.29;
    const depth=span(zs)+span(xs)*.24;
    const range=Math.max(width/Math.max(.4,aspect*.72),depth*.83+span(ys));
    rig={target:[mid(xs),mid(ys),mid(zs)+.8],yaw:.28,pitch:1.03,
      radius:clamp(range*1.40,25,176),fov:51};
  }
  function reset(){
    drag=null;
    tool="select";
    plane=0;
    brush={...brush,h:0};
    engine.select(-1);
    api.sync();
    fit();
    $("builder").classList.remove("properties");
    refresh();
  }
  function refresh(){
    const state=api.state();
    const selected=selection();
    const p=tool==="place"?brush:selected;
    plane=p?p.h/2:0;
    $("edit-name").innerHTML='<span>'+esc(engine.name())+'</span>'+icon("brush");
    document.querySelector('[data-act="undo"]').disabled=!state.undo;
    document.querySelector('[data-act="redo"]').disabled=!state.redo;
    $("tools").innerHTML=modes.map((v,i)=>button("tool",titles[i],"icon-only bare"+(tool===v?" selected":""),v,v)).join("");
    const scroll=$("tray").scrollLeft;
    $("tray").innerHTML=kinds.slice(0,7).map((name,i)=>
      '<button data-act="kit" data-v="'+i+'" class="'+(tool==="place"&&brush.kind===i?"selected":"")+'">'+
      stamp(i)+name+'</button>').join("");
    $("tray").scrollLeft=scroll;
    const inspector=$("inspector");
    const previousScroll=inspector.scrollTop;
    if (!p) {
      inspector.innerHTML='<h3>Course</h3><p>'+state.length+' platforms · '+state.flags+' flags<br>'+
        state.ribbons+' ribbons</p><label>Scenery<select id="theme">'+
        themes.map((v,i)=>'<option value="'+i+'" '+(state.theme===i?"selected":"")+'>'+v+'</option>').join("")+
        '</select></label><p>'+(state.isolated>=0 ? "A flag or finish looks out of reach. Add a landing pad." :
          "Select a platform to move it or change its size and paint.")+'</p>'+
        button("help","Editor guide","outline","help");
    } else {
      const index=(p.kind===3 && p.order)?" "+p.order:"";
      const paint=ink.map((color,i)=>'<button style="background:'+color+'" data-act="paint" data-v="'+i+
        '" class="'+(p.ink===i?"selected":"")+'" title="'+paints[i]+'" aria-label="Paint '+paints[i]+'">'+
        (p.ink===i?icon("check"):"")+'</button>').join("");
      const order=tool!=="place"&&p.kind===3?
        '<div class="actions">'+
        '<button data-act="earlier" '+(p.order===1?"disabled":"")+'>Earlier</button>'+
        '<button data-act="later" '+(p.order===state.flags?"disabled":"")+'>Later</button></div>':"";
      const extra=tool==="place"||p.kind>=7?"":
        button("duplicate","Duplicate","icon-only bare")+button("delete","Delete","icon-only bare danger");
      inspector.innerHTML='<div class="row-title">'+stamp(p.kind)+'<div><small>'+
        (tool==="place"?"Placing":"Selected")+'</small><h3>'+kinds[p.kind]+index+'</h3></div></div><p>'+
        about[p.kind]+'</p>'+order+part("w","Width",p.w,2,14)+part("d","Depth",p.d,2,14)+part("h","Height",p.h,-12,48)+
        '<div class="swatches">'+paint+'</div><label class="line">Ribbon<input id="ribbon" type="checkbox" '+
        (p.ribbon?"checked":"")+'></label><div class="actions">'+button("rotate","Rotate","icon-only bare")+extra+'</div>';
    }
    inspector.scrollTop=previousScroll;
    $("hint").textContent=({
      place:"Tap the grid to add a "+kinds[brush.kind].toLowerCase(),
      select:selected?"Drag to move · arrows to nudge":"Pick a platform below or select one in the yard",
      orbit:"Drag to orbit the camera",pan:"Drag to move the view",erase:"Tap a platform to remove it"
    })[tool];
    canvas.style.cursor=tool==="orbit"||tool==="pan"?"grab":tool==="select"?"default":"crosshair";
  }
  function setTool(next){
    tool=next;
    drag=null;
    engine.clearPreview();
    engine.select(-1);
    api.sync();
    refresh();
  }
  function commit(error){
    if(error) api.toast(errors[error]);
    api.sync();
    if(!error) api.save();
    refresh();
  }
  function patch(delta){
    if(tool==="place"){
      brush={...brush,...delta};
      engine.clearPreview();
      refresh();
    }else if(selection()){
      commit(engine.pad({...selection(),...delta},{replace:true}));
    }
  }
  function action(id,value){
    const p=tool==="place"?brush:selection();
    if(id==="tool")setTool(value);
    else if(id==="kit"){
      const kind=Number(value);
      brush={...brush,kind,ink:kitColors[kind],turn:0,ribbon:false};
      setTool("place");
      $("builder").classList.remove("properties");
    }else if(id==="props")$("builder").classList.toggle("properties");
    else if(id==="fit")fit();
    else if(id==="zoom-in"||id==="zoom-out")rig.radius=clamp(rig.radius*(id==="zoom-in"?.79:1.26),8,205);
    else if(id==="dimension"&&p) {
      const key=value[0],inc=value[1]==="+"?1:-1;
      const v=key==="h"?clamp(p.h+inc,-12,48):clamp(p[key]+inc,2,14);
      patch({[key]:v});
    }else if(id==="paint")patch({ink:Number(value)});
    else if(id==="rotate"&&tool==="place")patch({w:p.d,d:p.w,turn:(p.turn+1)%4});
    else if(["undo","redo","delete","duplicate","rotate","earlier","later","theme"].includes(id)){
      engine.clearPreview();
      if(id==="undo"||id==="redo")tool="select";
      commit(engine.edit(id,Number(value)||0));
    }else return false;
    return true;
  }

  function pointer(e) {
    const ndc=[2*e.clientX/canvas.clientWidth-1,1-2*e.clientY/canvas.clientHeight];
    const {eye,ray}=frame();
    return {origin:eye,dir:ray(...ndc)};
  }
  function ground(e,h) {
    const {origin,dir}=pointer(e);
    if(dir[1]>=-.00001)return null;
    const t=(h*.5-origin[1])/dir[1];
    if(t<=0)return null;
    const [x,,z]=add(origin,mul(dir,t));
    return {x:Math.round(x),z:Math.round(z)};
  }
  function point(e) {
    const {origin,dir}=pointer(e);
    return engine.pick(origin,dir);
  }
  function candidate(e) {
    const base=drag?.type==="move"?drag.pad:brush;
    const at=ground(e,base.h);
    if(!at)return null;
    if(drag?.type==="move"){
      return {...base,x:base.x+at.x-drag.begin.x,z:base.z+at.z-drag.begin.z};
    }
    return {...base,...at};
  }
  function moveCamera(dx,dz) {
    const s=Math.sin(rig.yaw),c=Math.cos(rig.yaw);
    rig.target[0]=clamp(rig.target[0]+c*dx-s*dz,-75,75);
    rig.target[2]=clamp(rig.target[2]+s*dx+c*dz,-75,75);
  }
  canvas.addEventListener("pointerdown",e=>{
    if(!enabled()||drag)return;
    canvas.setPointerCapture(e.pointerId);
    const type=e.button===2?"orbit":e.button===1||e.shiftKey?"pan":tool;
    drag={id:e.pointerId,x:e.clientX,y:e.clientY,type,dx:0,dy:0};
    if(type==="select"){
      const id=point(e);
      engine.select(id);
      api.sync();
      refresh();
      if(id>=0){
        drag.type="move";
        drag.pad=selection();
        drag.begin=ground(e,drag.pad.h);
      }else drag.type="pan";
    }
  });
  canvas.addEventListener("pointermove",e=>{
    if(!enabled())return;
    if(!drag){
      if(tool==="place"){
        const next=candidate(e);
        if(next)engine.pad(next,{preview:true});
        else engine.clearPreview();
      }
      return;
    }
    if(e.pointerId!==drag.id)return;
    const dx=e.clientX-drag.x,dy=e.clientY-drag.y;
    drag.dx+=dx;drag.dy+=dy;
    drag.x=e.clientX;drag.y=e.clientY;
    if(drag.type==="orbit"){
      rig.yaw+=dx*.008;
      rig.pitch=clamp(rig.pitch+dy*.006,.28,1.545);
    }else if(drag.type==="pan"){
      const scale=rig.radius/canvas.clientHeight;
      moveCamera(-dx*scale,-dy*scale/Math.max(.39,Math.sin(rig.pitch)));
    }else if(["move","place"].includes(drag.type)){
      const next=candidate(e);
      if(next)engine.pad(next,{preview:true,replace:drag.type==="move"});
    }
  });
  function end(e,cancel){
    if(!drag||e.pointerId!==drag.id)return;
    engine.clearPreview();
    if(!cancel && enabled()){
      if(drag.type==="place"||drag.type==="move"&&Math.hypot(drag.dx,drag.dy)>5){
        const p=candidate(e);
        if(p)commit(engine.pad(p,{replace:drag.type==="move"}));
      }else if(drag.type==="erase"){
        const i=point(e);
        if(i>=0){engine.select(i);commit(engine.edit("delete"));}
      }
    }
    drag=null;
  }
  canvas.addEventListener("pointerup",e=>end(e,false));
  canvas.addEventListener("pointercancel",e=>end(e,true));
  canvas.addEventListener("pointerleave",()=>{if(enabled()&&!drag)engine.clearPreview();});
  canvas.addEventListener("wheel",e=>{
    if(!enabled())return;
    e.preventDefault();
    rig.radius=clamp(rig.radius*Math.exp(e.deltaY*.0015),8,205);
  },{passive:false});
  $("inspector").addEventListener("change",e=>{
    if(e.target.id==="ribbon")patch({ribbon:e.target.checked});
    if(e.target.id==="theme")action("theme",e.target.value);
  });
  function key(code,ctrl,shift){
    if(ctrl&&code==="KeyZ")action(shift?"redo":"undo");
    else if(ctrl&&code==="KeyY")action("redo");
    else if(code==="Delete"||code==="Backspace")action("delete");
    else if(code==="KeyR")action("rotate");
    else if(code==="KeyQ"||code==="KeyE")action("dimension",code==="KeyQ"?"h-":"h+");
    else if(code==="KeyF")fit();
    else if(code==="KeyV")setTool("select");
    else if(code==="KeyG")setTool("place");
    else if(code==="KeyD"&&shift)action("duplicate");
    else if(code==="Escape")setTool("select");
    else if(/^Digit[1-7]$/.test(code))action("kit",String(Number(code.slice(-1))-1));
    else if(code.startsWith("Arrow")&&selection()&&tool==="select"){
      const p=selection();
      patch({x:p.x+Number(code==="ArrowRight")-Number(code==="ArrowLeft"),
        z:p.z+Number(code==="ArrowDown")-Number(code==="ArrowUp")});
    }
  }
  function pan(x,z,dt){moveCamera(x*dt*rig.radius*.56,z*dt*rig.radius*.56);}
  function cancel(){drag=null;engine.clearPreview();}
  return {reset,refresh,action,pan,key,cancel,commit,view:()=>({rig,gridHeight:plane})};
}
