import { ink, paints, kinds, themes, errors } from "./engine.js";
import { icon, stamp, kitColors, button, esc, plural } from "./art.js";
import { camera, add, mul } from "./view.js";
import { brief } from "./repairs.js";
import { bell, bridge, paired, channelFor, describe, warning } from "./bells.js";

const $ = id => document.getElementById(id);
const modes = ["select","place","pan","orbit","erase"];
const titles = ["Select and move","Place","Pan","Orbit","Erase"];
const about = [
  "A stable landing pad.", "Launch higher on contact.", "Slides two units each way. Rotate to change its path.",
  "Racers must land here in flag order.", "Tears away after a short wait, then returns.",
  "Catch the updraft for a high jump.", "A quick push along the arrows.",
  "The run starts here.", "Visit all flags before landing here.",
  "A striped balloon. Racers can fly through it.", "A festival windsock. Rotate to face the wind.",
  "An island in the sky. Its blades spin as you race.",
  "Fly through the center to lift off and refill your wings. Rotate to turn the opening."
];
const prop=kind=>kind>=9&&kind<=11;
const tidePhase=turn=>["low","rising","high","falling"][turn];
const clamp=(n,a,b)=>Math.min(b,Math.max(a,n));
const part = (key,title,val,min,max) => '<div class="line"><label>'+title+'</label><div class="adjust">'+
  '<button data-act="dimension" data-v="'+key+'-" aria-label="Decrease '+title+'" '+(val<=min?"disabled":"")+'>'+icon("minus")+'</button>'+
  '<b>'+(key==="h"?val/2:val)+'</b><button data-act="dimension" data-v="'+key+'+" aria-label="Increase '+
  title+'" '+(val>=max?"disabled":"")+'>'+icon("plus")+'</button></div></div>';

// Only the brush and camera live in JavaScript. Picking, validation, history,
// platform changes and serialization use the same Rust document as play.
export function createEditor(engine, canvas, api) {
  let tool="select", drag=null, plane=0, scenery=false;
  let brush={kind:0,x:0,h:0,z:0,w:4,d:4,ink:1,turn:0,ribbon:false};
  let rig,overview=null,inspected=-1,focus,panelHeight=0;
  const phone=matchMedia("(max-width:600px) and (orientation:portrait)");
  const horizontal=matchMedia("(max-height:540px) and (orientation:landscape)");
  const aspect=()=>canvas.clientWidth/canvas.clientHeight;
  const frame=()=>camera(currentRig(),aspect());
  const enabled=()=>api.active() && api.state().mode===2;
  const selection=()=>api.pads()[api.state().selected];
  const fixed=i=>i>=0&&i<api.job()?.fixed;
  const allowed=kind=>!api.job()||(api.job().kinds & (1<<kind))!==0;
  // The phone inspector sits below the scene. A temporary close-up keeps
  // the selected piece in view while changing its height, paint or heading.
  function properties(open){
    $("builder").classList.toggle("properties",open);
    const toggle=$("show-props");
    toggle.setAttribute("aria-expanded",String(open));
    toggle.setAttribute("aria-label",open?"Close properties":"Piece properties");
    toggle.innerHTML=icon(open?"close":"sliders");
    measurePanel();
  }
  function measurePanel(){
    if(!(phone.matches||horizontal.matches)||!$("builder").classList.contains("properties")||!selection()||tool==="place"){
      if(overview)rig=overview;
      overview=null;
      inspected=-1;
      return;
    }
    panelHeight=$("inspector").offsetHeight;
    const p=selection(), id=api.state().selected;
    const width=canvas.clientWidth,height=canvas.clientHeight;
    const size=Math.max(p.w,p.d);
    const wide=(size+1.45)*1.75*height/Math.max(150,width-(horizontal.matches?295:0));
    const space=Math.max(140,height-(horizontal.matches?156:panelHeight+100));
    const tall=(size*(prop(p.kind)?1.65:1)+1.7)*height*1.4/space;
    const target=[p.x,p.h/2,p.z];
    const radius=Math.max(13,wide,tall);
    if(overview && id===inspected){
      rig.target=add(rig.target,add(target,mul(focus,-1)));
      rig.radius=Math.max(rig.radius,radius);
    }else{
      if(!overview)overview=rig;
      rig={target,yaw:.54,pitch:p.kind>=9?.56:.78,radius,fov:51};
    }
    inspected=id;
    focus=target;
  }
  function currentRig(){
    if(!overview){
      // Clear the repair tray and its second line of text on short phones.
      const h=canvas.clientHeight;
      if(!api.job()||canvas.clientWidth>=h||h>=780)return rig;
      const {above,lens}=camera(rig,aspect());
      const pixels=Math.min(36,(780-h)*.2);
      return {...rig,target:add(rig.target,mul(above,-2*pixels/h*rig.radius/lens[1]))};
    }
    const {across,above,lens}=camera(rig,aspect());
    const offsetY=(horizontal.matches?17:panelHeight+18-76)/canvas.clientHeight;
    const offsetX=(horizontal.matches?-242:40)/canvas.clientWidth;
    const up=mul(above,-offsetY*rig.radius/lens[1]);
    const right=mul(across,-offsetX*rig.radius/lens[0]);
    return {...rig,target:add(rig.target,add(up,right))};
  }
  function fit(){
    // In a repair, frame the actual crossings. A large balloon off the
    // course should not shrink a platform below the size of a fingertip.
    const pads=api.job()?api.pads().filter(p=>!prop(p.kind)):api.pads();
    const xs=pads.flatMap(p=>[p.x-p.w/2,p.x+p.w/2]);
    const zs=pads.flatMap(p=>[p.z-p.d/2,p.z+p.d/2]);
    const ys=pads.flatMap(p=>{
      const r=p.kind===13?2.5:p.kind>=9?Math.max(p.w,p.d)*.84:0;
      return [p.h/2-r,p.h/2+r];
    });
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
    drag=cursor=null;
    tool="select";
    plane=0;
    scenery=false;
    brush={kind:0,x:0,h:0,z:0,w:4,d:4,ink:1,turn:0,ribbon:false};
    engine.select(-1);
    api.sync();
    properties(false);
    fit();
    refresh();
  }
  function trayDirection(){
    const list=$("palette"), arrow=$("browse-kit");
    const atEnd=list.scrollLeft+list.clientWidth+2>=list.scrollWidth;
    arrow.classList.toggle("back",atEnd);
    arrow.setAttribute("aria-label",atEnd?"First pieces":"More pieces");
  }
  function fitTray(){
    const list=$("palette"), arrow=$("browse-kit");
    arrow.hidden=true;
    arrow.hidden=list.scrollWidth<=list.clientWidth;
    trayDirection();
  }
  $("palette").addEventListener("scroll",trayDirection);
  addEventListener("resize",()=>{
    if(api.state()?.mode!==2)return;
    fitTray();
    inspected=-1;
    measurePanel();
  });
  function refresh(){
    const state=api.state();
    const selected=selection();
    const p=tool==="place"?brush:selected;
    const job=api.job();
    // Keep lower decks legible after installing a high hoop.
    plane=p&&(!job||tool==="place")?p.h/2:0;
    $("builder").classList.toggle("repair",!!job);
    $("edit-name").dataset.act=job?"file":"rename";
    $("edit-name").innerHTML='<span>'+esc(engine.name())+'</span>'+icon(job?"spanner":"brush");
    document.querySelector('[data-act="undo"]').disabled=!state.undo;
    document.querySelector('[data-act="redo"]').disabled=!state.redo;
    $("tools").innerHTML=modes.map((v,i)=>button("tool",titles[i],"icon-only bare"+(tool===v?" selected":""),v,v)).join("")+
      (job?"":button("lab","Flight Lab","icon-only bare","arc"));
    const scroll=$("palette").scrollLeft;
    const pieces=job?kit.filter(allowed):scenery?[9,10,11]:[0,1,2,3,4,5,6,12,13,bell,bridge];
    $("switch-kit").hidden=!!job;
    $("repair-kit").hidden=!job;
    if(job){
      $("repair-tally").textContent=job.installed+"/"+job.budget;
      $("repair-tally").setAttribute("aria-label",job.installed+" of "+job.budget+" parts fitted");
    }
    $("switch-kit").innerHTML=scenery?stamp(0)+"Platforms":stamp(9)+"Scenery";
    $("palette").innerHTML=pieces.map(i=>
      '<button data-act="kit" data-v="'+i+'" class="'+(tool==="place"&&brush.kind===i?"selected":"")+'">'+
      stamp(i)+kinds[i]+'</button>').join("");
    if(job&&!job.remaining){
      // With the kit empty, each part in the tray selects an installed piece.
      $("palette").innerHTML=api.pads().slice(job.fixed).map(({kind},i)=>
        '<button data-act="pick-part" data-v="'+(job.fixed+i)+'" class="'+
        (state.selected===job.fixed+i?"selected":"")+'">'+stamp(kind)+kinds[kind]+(job.budget>1?" "+(i+1):"")+'</button>').join("");
    }
    const inspector=$("inspector");
    const previousScroll=inspector.scrollTop;
    if(job&&(!p||(tool!=="place"&&fixed(state.selected)))){
      inspector.innerHTML=brief(job)+
        (p?'<p class="fixed-note">'+icon("lock")+kinds[p.kind]+' · fixed</p>':'')+
        button("help","Editor guide","outline","help");
    }else if (!p) {
      const props=api.pads().filter(p=>prop(p.kind)).length;
      const hoops=api.pads().filter(p=>p.kind===12).length;
      const airborne=hoops?' · '+plural(hoops,"hoop"):'';
      inspector.innerHTML='<h3>Course</h3><p>'+plural(state.length-props-hoops,"platform")+
        ' · '+plural(props,"prop")+airborne+'<br>'+
        plural(state.flags,"flag")+' · '+plural(state.ribbons,"ribbon")+'</p><label>Sky theme<select id="theme">'+
        themes.map((v,i)=>'<option value="'+i+'" '+(state.theme===i?"selected":"")+'>'+v+'</option>').join("")+
        '</select></label><p>'+(warning(state) || (state.isolated>=0 ? "A flag or finish looks out of reach. Add a landing pad." :
          "Select a piece to move it or change its size and paint."))+'</p>'+
        button("lab","Flight Lab","navy","arc")+
        button("help","Editor guide","outline","help");
    } else {
      const linked=paired(p);
      const index=linked?" "+(p.ink+1):(p.kind===3 && p.order)?" "+p.order:"";
      const paint=ink.map((color,i)=>'<button style="background:'+color+'" data-act="paint" data-v="'+i+
        '" class="'+(p.ink===i?"selected":"")+'" title="'+paints[i]+'" aria-pressed="'+(p.ink===i)+
        '" aria-label="'+(linked?"Channel "+(i+1)+" · ":"Paint ")+paints[i]+'">'+
        (linked?'<b class="paint-number">'+(i+1)+'</b>':p.ink===i?icon("check"):"")+'</button>').join("");
      const order=tool!=="place"&&p.kind===3?
        '<div class="actions">'+
        '<button data-act="earlier" '+(p.order===1?"disabled":"")+'>Earlier</button>'+
        '<button data-act="later" '+(p.order===state.flags?"disabled":"")+'>Later</button></div>':"";
      const extra=tool==="place"||p.kind===7||p.kind===8?"":
        (job?"":button("duplicate","Duplicate","icon-only bare"))+button("delete","Delete","icon-only bare danger");
      inspector.innerHTML='<div class="piece-intro"><div class="row-title">'+stamp(p.kind,linked?p.ink:undefined)+'<div><small>'+
        (tool==="place"?"Placing":"Selected")+'</small><h3>'+kinds[p.kind]+index+'</h3></div></div><p>'+
        (linked?describe(p,api.pads()):p.kind===13?"Starts "+tidePhase(p.turn)+". Rotate to change timing. Height sets the middle of the ride.":about[p.kind])+
        '</p></div>'+order+'<div class="piece-size">'+
        part("w","Width",p.w,2,14)+part("d","Depth",p.d,2,14)+part("h","Height",p.h,-12,48)+
        '</div><div class="swatches">'+paint+'</div><div class="piece-actions">'+
        (prop(p.kind)?'':'<label class="line">Ribbon<input id="ribbon" type="checkbox" '+
        (p.ribbon?"checked":"")+'></label>')+'<div class="actions">'+button("rotate","Rotate","icon-only bare")+extra+'</div></div>';
    }
    inspector.scrollTop=previousScroll;
    measurePanel();
    $("hint").textContent=({
      place:"Tap the grid to add a "+kinds[brush.kind].toLowerCase(),
      select:selected?(document.body.classList.contains("touch")?"Drag to move · sliders to edit":"Drag to move · arrows to nudge"):scenery?"Place scenery beside the course":"Choose a piece or select one in the yard",
      orbit:"Drag to orbit the camera",pan:"Drag to move the view",erase:"Tap a piece to remove it"
    })[tool];
    if(paired(p)&&tool==="place")$("hint").textContent="Place "+kinds[p.kind]+" "+(p.ink+1)+" · Match the number";
    if(!p&&!job&&tool==="select"&&warning(state))$("hint").textContent=warning(state);
    if(job&&tool==="select"){
      $("hint").textContent=fixed(state.selected)?"Original course · fixed":
        job.remaining?"Choose a part or try Hint":"Test your repair. Use every part.";
    }
    // Measure only after Hint, Place and Test have settled. A hidden
    // button's old width could otherwise leave a redundant browse arrow.
    gridStatus();
    fitTray();
    $("palette").scrollLeft=scroll;
    trayDirection();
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
    if(!error){
      if(api.job()){
        if(tool==="place")tool="select";
        cursor=null;
      }
      api.save();
    }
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
    if(id==="suggest")suggest();
    else if(id==="install")placeGrid();
    else if(id==="trial")api.action("test");
    else if(id==="pick-part")choose(Number(value));
    else if(id==="tool"){
      cursor=null;
      if(value==="place"&&!allowed(brush.kind)){
        const hint=api.job().suggestion;
        if(!hint)return api.toast(errors[11]);
        brush={...hint};
      }
      setTool(value);
    }
    else if(id==="browse"){
      const list=$("palette");
      const end=list.scrollWidth-list.clientWidth;
      const more=list.scrollLeft+list.clientWidth;
      const next=end-more<=18?end:more-list.clientWidth*.16;
      list.scrollLeft=$("browse-kit").classList.contains("back")?0:next;
      trayDirection();
    }else if(id==="shelf"){
      scenery=!scenery;
      if(scenery!==prop(brush.kind)){
        const kind=scenery?9:0;
        brush={...brush,kind,h:brush.kind===12?0:brush.h,ink:kitColors[kind],turn:0,w:4,d:4,ribbon:false};
      }
      setTool("select");
      $("palette").scrollLeft=0;
      properties(false);
    }else if(id==="kit"){
      const kind=Number(value);
      if(!allowed(kind))return api.toast(errors[api.job().remaining?12:11]);
      const sizes={9:[4,4],10:[6,3],11:[6,5],12:[6,2],13:[6,6],[bell]:[5,4],[bridge]:[5,4]};
      const [w,d]=sizes[kind]??(brush.kind>=9?[4,4]:[brush.w,brush.d]);
      const h=kind===12?6:brush.kind===12?0:brush.h;
      scenery=prop(kind);
      brush={...brush,kind,w,d,h,ink:channelFor(kind,p,api.state(),kitColors[kind]),turn:0,ribbon:kind===12};
      setTool("place");
      properties(false);
      const list=$("palette"), selected=list.querySelector(".selected");
      if(selected){
        const box=selected.getBoundingClientRect(), area=list.getBoundingClientRect();
        if(box.left<area.left || box.right>area.right){
          list.scrollLeft+=box.left-area.left+(box.width-area.width)/2;
          trayDirection();
        }
      }
    }else if(id==="props")properties(!$("builder").classList.contains("properties"));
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
    leaveGrid();
    canvas.setPointerCapture(e.pointerId);
    const type=e.button===2?"orbit":e.button===1||e.shiftKey?"pan":tool;
    drag={id:e.pointerId,x:e.clientX,y:e.clientY,type,dx:0,dy:0};
    if(type==="select"){
      const id=point(e);
      engine.select(id);
      api.sync();
      refresh();
      if(id>=0&&!fixed(id)){
        drag.type="move";
        drag.pad=selection();
        drag.begin=ground(e,drag.pad.h);
      }else drag.type="pan";
    }
  });
  canvas.addEventListener("pointermove",e=>{
    if(!enabled())return;
    if(!drag){
      if(tool==="place"&&!cursor){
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
  canvas.addEventListener("pointerleave",()=>{if(enabled()&&!drag&&!cursor)engine.clearPreview();});
  canvas.addEventListener("wheel",e=>{
    if(!enabled())return;
    e.preventDefault();
    rig.radius=clamp(rig.radius*Math.exp(e.deltaY*.0015),8,205);
  },{passive:false});
  $("inspector").addEventListener("change",e=>{
    if(e.target.id==="ribbon")patch({ribbon:e.target.checked});
    if(e.target.id==="theme")action("theme",e.target.value);
  });
  // A precise placement follows the same preview, validation and history
  // path as a drag. Nothing is appended until Enter or A confirms the spot.
  let cursor=null, drawn=false;
  const kit=[0,1,2,3,4,5,6,12,13,bell,bridge,9,10,11];
  function gridStatus(){
    const hint=$("hint");
    const place=tool==="place";
    const p=place&&cursor?{...brush,...cursor}:selection();
    const job=api.job();
    if(job){
      const placing=!!(place&&cursor);
      const kit=$("repair-kit");
      kit.querySelector('[data-act="suggest"]').hidden=!job.remaining||placing;
      kit.querySelector('[data-act="install"]').hidden=!placing;
      kit.querySelector('[data-act="trial"]').hidden=!!job.remaining;
    }
    if(!cursor||!p){
      hint.removeAttribute("data-grid");
      return;
    }
    const code=place?engine.pad(p,{preview:true}):0;
    const title=kinds[p.kind]+(paired(p)?" "+(p.ink+1):p.kind===13?" "+tidePhase(p.turn):"")+" · X "+p.x+" · Z "+p.z+" · H "+p.h/2;
    const confirm=document.body.hasAttribute("data-pad")?"A":"Enter";
    const note=code?errors[code]:place?job&&document.body.classList.contains("touch")?
      "Preview":confirm+" to place":paired(p)?(confirm==="A"?"A":"C")+" changes number":"Selected";
    hint.dataset.grid=code?"blocked":place?"ready":"piece";
    hint.textContent=title+" · "+note;
    drawn=true;
  }
  function keepInView(p){
    const [x,y,z]=rig.target;
    if(Math.hypot(p.x-x,(p.h/2-y)*.7,p.z-z)>rig.radius*.22*Math.min(1,aspect())){
      rig.target=[p.x,p.h/2,p.z];
    }
  }
  function suggest(){
    const hint=engine.repairStatus(tool==="place"?brush.kind:-1)?.suggestion;
    if(!hint)return;
    properties(false);
    brush={...hint};
    cursor={x:hint.x,z:hint.z};
    setTool("place");
    keepInView(hint);
  }
  function startGrid(kind){
    if(!allowed(kind))return api.toast(errors[api.job().remaining?12:11]);
    cursor??={x:Math.round(rig.target[0]),z:Math.round(rig.target[2]-.8)};
    action("kit",kind);
    keepInView({...brush,...cursor});
  }
  function moveGrid(direction,distance=1){
    const dx=(Number(direction==="right")-Number(direction==="left"))*distance;
    const dz=(Number(direction==="down")-Number(direction==="up"))*distance;
    if(tool==="place"){
      if(!cursor)startGrid(brush.kind);
      cursor={x:clamp(cursor.x+dx,-72,72),z:clamp(cursor.z+dz,-72,72)};
      gridStatus();
      keepInView({...brush,...cursor});
    }else if(selection()&&tool==="select"){
      const p=selection();
      cursor={x:p.x,z:p.z};
      patch({x:p.x+dx,z:p.z+dz});
      cursor={x:selection().x,z:selection().z};
      keepInView(selection());
    }else cycle(1);
  }
  function placeGrid(){
    if(tool!=="place"||!cursor){
      if(api.job())return api.job().remaining?suggest():api.action("test");
      return startGrid(brush.kind);
    }
    const error=engine.pad({...brush,...cursor});
    // The precision label already includes the rejection reason.
    // A second toast would cover the coordinates on small touch devices.
    if(error)return gridStatus();
    tool="select";
    commit(0);
  }
  function choose(index){
    properties(false);
    engine.clearPreview();
    engine.select(index);
    api.sync();
    tool="select";
    const p=selection();
    cursor={x:p.x,z:p.z};
    keepInView(p);
    refresh();
  }
  function cycle(delta){
    const first=api.job()?.fixed||0;
    const before=api.state().selected-first, size=api.state().length-first;
    if(!size)return;
    const index=before<0?(delta<0?size-1:0):(before+delta+size)%size;
    choose(index+first);
  }
  function leaveGrid(){
    if(!cursor)return;
    cursor=null;
    drawn=false;
    engine.clearPreview();
    refresh();
  }
  function controller(p,dt){
    if(p.pressed(9))return api.action("file");
    if(p.pressed(3))return api.action("test");
    if(p.pressed(8))return action(p.down(4)?"redo":"undo");
    if(p.pressed(10)||p.pressed(11))return cycle(p.pressed(10)?-1:1);
    if(p.pressed(1)){
      leaveGrid();
      return setTool("select");
    }
    if(p.pressed(4)||p.pressed(5)){
      const step=p.pressed(5)?1:-1;
      const list=kit.filter(allowed);
      if(!list.length)return cycle(step);
      const current=list.indexOf(brush.kind);
      return startGrid(list[current<0?0:(current+step+list.length)%list.length]);
    }
    if(p.pressed(0)){
      const piece=selection();
      if(tool==="select"&&paired(piece))return action("paint",(piece.ink+1)%ink.length);
      return placeGrid();
    }
    if(p.pressed(2))return action("rotate");
    if(p.pressed(6)||p.pressed(7))return action("dimension",p.pressed(6)?"h-":"h+");
    if(p.direction)moveGrid(p.direction);
    rig.yaw+=p.rx*dt*2.15;
    rig.pitch=clamp(rig.pitch+p.ry*dt*1.8,.28,1.545);
  }
  function key(code,ctrl,shift){
    if(ctrl&&code==="KeyZ")action(shift?"redo":"undo");
    else if(ctrl&&code==="KeyY")action("redo");
    else if(code==="Delete"||code==="Backspace")action("delete");
    else if(code==="KeyR")action("rotate");
    else if(code==="KeyQ"||code==="KeyE")action("dimension",code==="KeyQ"?"h-":"h+");
    else if(code==="KeyF")fit();
    else if(code==="PageUp"||code==="PageDown")cycle(code==="PageUp"?-1:1);
    else if(code==="Enter"||code==="NumpadEnter")placeGrid();
    else if(code==="BracketLeft"||code==="BracketRight"){
      action("dimension",(shift?"d":"w")+(code==="BracketLeft"?"-":"+"));
    }
    else if(code==="KeyV")setTool("select");
    else if(code==="KeyG")api.job()?suggest():startGrid(brush.kind);
    else if(code==="KeyJ")startGrid(12);
    else if(code==="KeyT")startGrid(13);
    else if(code==="KeyB")startGrid(shift?bridge:bell);
    else if(code==="KeyC"){
      const p=tool==="place"?brush:selection();
      if(paired(p))action("paint",(p.ink+(shift?-1:1)+ink.length)%ink.length);
    }
    else if(code==="KeyD"&&shift)action("duplicate");
    else if(code==="Escape"&&$("builder").classList.contains("properties"))properties(false);
    else if(code==="Escape")setTool("select");
    else if(/^Digit[1-7]$/.test(code))startGrid(Number(code.slice(-1))-1);
    else if(/^Digit[890]$/.test(code))startGrid(({Digit8:9,Digit9:10,Digit0:11})[code]);
    else if(code.startsWith("Arrow"))moveGrid(code.slice(5).toLowerCase(),shift?4:1);
  }
  function pan(x,z,dt){
    if(cursor&&!drawn)gridStatus();
    moveCamera(x*dt*rig.radius*.56,z*dt*rig.radius*.56);
  }
  function cancel(){drag=null;drawn=false;engine.clearPreview();}
  function adjust(index){
    choose(index);
    properties(true);
  }
  return {reset,refresh,action,pan,key,cancel,commit,controller,adjust,view:()=>({rig:currentRig(),gridHeight:plane})};
}
