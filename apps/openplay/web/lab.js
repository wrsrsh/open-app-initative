import { kinds } from "./engine.js";
import { bell, bridge, paired } from "./bells.js";
import { camera, add, mul } from "./view.js";
import { button, icon } from "./art.js";

const $=id=>document.getElementById(id);
const surface=p=>p&&(p.kind<8||p.kind===13||paired(p));
const aim=p=>surface(p)||p?.kind===8||p?.kind===12;
const lift=p=>p.kind===1||p.kind===5;
const methods=["Find a line","Jump now","Glide now","Run + jump","Run + glide","Edge jump","Edge glide"];
const views=["Side","Above","Behind"];
const label=(p,id)=>paired(p)?kinds[p.kind]+" "+(p.ink+1)+" · "+(id+1):
  kinds[p.kind]+(p.order?" "+p.order:"")+" · "+(id+1);
const choose=(id,title)=>
  '<label>'+title+'<select id="lab-'+id+'"></select></label>';
const choices=(list,selected)=>list.map((name,i)=>name?
  '<option value="'+i+'" '+(i===selected?"selected":"")+'>'+name+'</option>':"").join("");

// Choose a nearby pad ahead of the takeoff mark. The list remains in
// document order, so the same number means the same piece in both fields.
function nearest(pads,origin,targets,reverse=false){
  const a=pads[origin];
  let best=-1,cost=Infinity;
  pads.forEach((b,i)=>{
    if(origin===i||!targets(b))return;
    // A lift's rotation changes the starting time of its vertical travel.
    const dir=(a.kind===13?0:a.turn)*Math.PI/2;
    const dx=b.x-a.x,dz=b.z-a.z;
    const ahead=dx*Math.sin(dir)-dz*Math.cos(dir);
    const d=Math.hypot(dx,dz,(b.h-a.h)/2);
    const score=reverse?d:d+(d-ahead)*.95;
    if(score<cost){best=i;cost=score;}
  });
  return best;
}

export function flightLab(engine,pads,selected,last,reduced){
  const hasBell=p=>pads.some(q=>q.kind===bell&&q.ink===p.ink);
  const linked=pads.some(p=>p.kind===bridge&&hasBell(p));
  const start=p=>surface(p)&&(p.kind!==bridge||hasBell(p));
  let rung=linked&&!!last?.rung;
  let from=selected,to=-1,method=0,view=0,report;
  let slow=last?.slow??true;
  if(last&&selected===last.to&&start(pads[last.from])&&aim(pads[last.to])){
    // Return to the same test after adjusting the target in Properties.
    ({from,to,method,view}=last);
  }else if(!start(pads[selected])&&aim(pads[selected])){
    to=selected;
    from=nearest(pads,to,start,true);
  }
  if(!start(pads[from]))from=pads.findIndex(p=>p.kind===7);
  if(to<0)to=nearest(pads,from,aim);

  function speed(){
    return '<button id="lab-speed" data-act="lab-speed" aria-pressed="'+slow+'" aria-label="Practice at half speed" '+
      'title="Practice at half speed">'+(slow?"½ speed":"1× speed")+'</button>';
  }
  function toggleSpeed(){
    slow=!slow;
    $("lab-speed").setAttribute("aria-pressed",String(slow));
    $("lab-speed").textContent=slow?"½ speed":"1× speed";
  }
  function panel(){
    return speed()+'<div id="lab-fields">'+choose("from","Takeoff")+choose("to","Target")+
      choose("method","Try a move")+choose("view","View")+'</div>'+
      (linked?'<label class="test-bells"><input id="lab-bells" type="checkbox" '+
        (rung?"checked":"")+'>Practice with all bells rung</label>':"")+
      '<div id="finding" role="status" aria-atomic="true"></div>'+
      '<div class="lab-actions">'+button("lab-move","Edit target","outline","sliders")+
      button("lab-fly","Try it","primary","play")+'</div>';
  }

  function change(id){
    if(id==="lab-from"){
      from=Number($(id).value);
      if(from===to)to=nearest(pads,from,aim);
    }
    if(id==="lab-to")to=Number($(id).value);
    if(id==="lab-view")view=Number($(id).value);
    if(id==="lab-method")method=Number($(id).value);
    if(lift(pads[from])&&method>2)method=0;
    if(!id){
      $("lab-from").innerHTML=choices(pads.map((p,i)=>start(p)?label(p,i):""),from);
      $("lab-view").innerHTML=choices(views,view);
    }
    if(!id||id==="lab-from"){
      $("lab-to").innerHTML=choices(pads.map((p,i)=>aim(p)&&i!==from?label(p,i):""),to);
      const lines=lift(pads[from])?["Find a line","Ride the lift","Lift + glide"]:methods;
      $("lab-method").innerHTML=choices(lines,method);
    }
    if(id==="lab-view")return;
    if(id==="lab-bells")rung=$("lab-bells").checked;
    report=engine.chart(from,to,method,!reduced.matches,rung);
    if(!report)throw Error("Cannot preview this pair of pieces.");
    const {arrived,closest,touched,seconds}=report;
    const item=$("finding"),ring=pads[to].kind===12;
    item.dataset.hit=String(arrived);
    const off=pads[to].kind===bridge&&!(report.active&(1<<pads[to].ink));
    const number=pads[to].ink+1;
    const result=off?"Bridge "+number+" is closed":arrived?(ring?"Ring crossed":"Landed")+" · "+seconds.toFixed(2)+" s":
      touched>=0?"Lands on "+label(pads[touched],touched):
      closest<.1?"Narrow miss":"Missed by "+closest.toFixed(1)+" units";
    const dynamic=pads[to].kind===13||pads[from].kind===13;
    const assumed=pads[from].kind===bridge&&!rung?"Bell "+(pads[from].ink+1)+" starts on. ":"";
    const advice=off?(hasBell(pads[to])?"Try with all bells rung.":"Add Bell "+number+" in the editor."):
      arrived?assumed+guide(false):dynamic?"Try a different timing or rotate the lift.":
      method?"Try Find a line or adjust the target.":"Try a turn yourself or move the target closer.";
    item.innerHTML=icon(arrived?"check":"arc")+'<div><b>'+result+'</b><p>'+advice+'</p></div>';
  }
  function atRing(state){
    const [x,,z]=report.takeoff;
    // An analog stick may approach much more slowly than the example.
    // Keep the cue tied to the player's distance, even after a pause.
    const distance=Math.hypot(state.feet[0]-x,state.feet[2]-z);
    const radius=Math.min(slow?.92:1.25,report.jumpAt*2.7);
    return state.seconds>0&&report.jumpAt>0&&distance<radius;
  }
  function guide(live,pad=false,touch=false,tap=false,jump=false){
    const {lift,jumpAt,line}=report;
    const glide=line%2===0;
    const walk=live?(pad||touch?"Stick forward":"Hold W"):"Go straight";
    if(lift&&!glide)return walk+". Let the lift carry you.";
    const where=jumpAt===0?"now":"at the gold ring";
    const key=pad?"A":touch?"↑":"Space";
    if(!live)return walk+" and "+(glide?"glide ":"jump ")+where+".";
    const cue=glide&&!tap?"Hold ":"Tap ";
    if(jump)return cue+key+(tap&&!glide?" twice now!":" now!");
    if(tap&&!glide)return walk+". Tap "+key+" twice "+where+".";
    return walk+". "+cue+key+" "+where+".";
  }
  function rig(){
    const rect=$("dialog").getBoundingClientRect();
    const side=rect.left>innerWidth*.26&&rect.bottom>innerHeight*.39&&
      matchMedia("(orientation:landscape)").matches;
    const width=innerWidth,height=innerHeight;
    const w=side?rect.left:width,h=side?height:rect.top;
    const yaw=report.yaw+(view===0?-1.32:view===1?-.17:0);
    const pitch=[.39,1.37,.47][view];
    const fov=48;
    const bounds=[report.low,add(report.high,[0,2,0])];
    for(const id of [from,to]){
      const p=pads[id],r=p.kind===13?2.8:p.kind===12?Math.max(p.d,p.w)/2:1;
      const spread=p.kind===2?2:0;
      const half=[p.w*.5+spread,r,p.d*.5+spread];
      const center=[p.x,p.h/2,p.z];
      bounds.push(add(center,half),add(center,mul(half,-1)));
    }
    const low=[0,1,2].map(i=>Math.min(...bounds.map(p=>p[i])));
    const high=[0,1,2].map(i=>Math.max(...bounds.map(p=>p[i])));
    const target=mul(add(low,high),.5);
    const basis=camera({target,yaw,pitch,radius:0,fov},width/height);
    // Fit all corners using their depths, including high targets and a
    // tiny portrait window. Move the focus clear of the controls.
    let radius=8;
    const dot=(a,b)=>a.reduce((n,d,i)=>n+d*b[i],0);
    for(const x of [low[0],high[0]])for(const y of [low[1],high[1]])for(const z of [low[2],high[2]]){
      const point=add([x,y,z],mul(target,-1));
      const depth=dot(point,basis.ahead);
      const sx=dot(point,basis.across)*basis.lens[0];
      const sy=dot(point,basis.above)*basis.lens[1];
      const dx=width/w*(sx+depth*(1-w/width));
      const dy=height/h*(sy-depth*(1-h/height));
      radius=Math.max(radius,Math.max(Math.abs(dx),Math.abs(dy))*1.075-depth);
    }
    const horizontal=mul(basis.across,(1-w/width)*radius/basis.lens[0]);
    const vertical=mul(basis.above,(h/height-1)*radius/basis.lens[1]);
    return {target:add(target,add(horizontal,vertical)),yaw,pitch,radius,fov};
  }
  return {panel,change,rig,guide,atRing,speed,toggleSpeed,get slow(){return slow;},get report(){return report;},
    get target(){return label(pads[to],to);},get pair(){return {from,to,method,view,slow,rung};}};
}
