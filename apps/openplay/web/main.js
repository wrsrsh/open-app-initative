import { createEngine, errors, courseId, trails } from "./engine.js";
import { renderView } from "./view.js";
import { frameBudget } from "./quality.js";
import { pilotLog } from "./pilot.js";
import { splitNotice } from "./meet.js";
import { createEditor } from "./editor.js";
import { flightLab } from "./lab.js";
import { controls } from "./input.js";
import { createAudio } from "./sound.js";
import { cover, decorate, modal, raceHud, returnNotice, toast } from "./gallery.js";
import * as store from "./storage.js";

const $=id=>document.getElementById(id);
const canvas=$("sky"),dialog=$("dialog");
const options=store.preferences(), worlds=store.library();
const sound=createAudio();
const budget=frameBudget();
const reduced=matchMedia("(prefers-reduced-motion: reduce)");
const measure=new URL(location.href).searchParams.has("metrics");
let engine,render,input,editor,state,plan,best,result,removed,log,job;
let pendingJob=0,chapter=0,meet=null,lab=null,lastPair=null;
const lastCard=[0,4];
let index=0,worldID=null,saved=true,testing=false,learning=false,pages=[];
let running=false,repaint=true,elapsed=0,lastFrame=0,lastPaint=0,followY=0;

const active=()=>running&&!dialog.open;
const sync=()=>{
  state=engine.state();
  plan=engine.plan(state.length);
  job=engine.repairStatus();
  repaint=true;
};
function save(){
  if(!job&&worldID===null)return;
  saved=job?store.saveDraft(job,engine):store.saveWorld(worlds,worldID,engine,state);
  $("saved").textContent=saved?"Saved":"Storage full";
  if(!saved)toast("Save a .kite file before leaving. Browser storage is unavailable.");
}

function applyOptions(){
  document.body.classList.toggle("touch",options.touch);
  document.body.classList.toggle("contrast",options.contrast);
  engine.appearance(options.outfit,Number(options.ghost));
  state=engine.state();
  repaint=true;
}

function setScreen(name){
  document.body.dataset.screen=name;
  if(name==="race"||name==="builder")canvas.focus({preventScroll:true});
  $("toast").classList.remove("visible");
  input.stop();
  repaint=true;
}

function present(page,replace=false){
  input.stop();
  if(replace)pages=[];
  pages.push(page);
  modal(page,{state,name:engine.name(),index,test:testing,learning,options,worlds,result,removed,log,job,pendingJob,chapter,meet,lab});
  if(page==="lab")lab.change();
}
function dismiss(){
  if(dialog.open){
    dialog.close();
    // The dialog sits last in the document. Move the next Tab stop
    // back into this course, including when a pointer opened the menu.
    if(state.mode!==0)canvas.focus({preventScroll:true});
  }
  pages=[];
  input.stop();
  lastFrame=performance.now();
  repaint=true;
}
function close(){
  if(pages.at(-1)==="lab")return build(false);
  if(lab&&pages.at(-1)==="finish")return examine();
  if(pages.at(-1)==="podium")return meet.pilot<0?gallery():present("leave-meet");
  if(pages.at(-1)==="finish")return testing?build(false):gallery();
  pages.pop();
  if(pages.length)present(pages.pop());
  else dismiss();
}

// The practice lane is available from Sunfish Pier only. Leave the
// selected trail, saved yards and race records untouched.
function lesson(enabled){
  learning=enabled;
  engine.open(enabled?6:0,0);
}
function gallery(){
  dismiss();
  meet=lab=lastPair=null;
  if(learning)lesson(false);
  testing=false;
  engine.mode(0);
  sync();
  best=store.record(store.signature(engine));
  setScreen("lobby");
  cover(engine.name(),state,index,best,log);
}

function bundled(number){
  if(!Number.isInteger(number)||!trails[number])return;
  learning=false;
  index=number;
  lastCard[Number(index>=4)]=index;
  worldID=null;
  engine.open(courseId(number),0);
  gallery();
}
function local(item,toEdit){
  if(!item)return;
  const code=engine.load(store.unpack(item.data));
  if(code)return toast(errors[code]);
  worldID=item.id;
  index=-1;
  if(toEdit)build(true);
  else gallery();
}

// A repair borrows the editor without changing which world was open.
// Return to that world on exit, even if it was a personal course.
function leave(toBoard){
  if(!job)return gallery();
  if(worldID===null)bundled(index);
  else local(worlds.find(w=>w.id===worldID),false);
  if(toBoard)present("club",true);
}
function openJob(id,reset=false){
  if(!Number.isInteger(id)||id<0||id>=log.badges.length)return;
  const draft=reset?null:store.draft(id);
  const code=draft?.damaged?9:engine.repair(id,draft===null?null:store.unpack(draft.data));
  if(code){
    pendingJob=id;
    return present("broken-draft");
  }
  build(true);
}
function fresh(){
  worldID=crypto.getRandomValues(new Uint32Array(1))[0];
  while(worlds.some(w=>w.id===worldID))worldID++;
  index=-1;
  build(true);
}

function build(initial){
  if(initial)lastPair=null;
  else if(lab)lastPair=lab.pair;
  lab=null;
  dismiss();
  testing=false;
  engine.mode(2);
  sync();
  setScreen("builder");
  if(initial)editor.reset();
  else editor.refresh();
  save();
}
// The builder keeps its selection and camera. Each line uses a temporary
// run with its own target, independent of the regular course timer.
function examine(){
  if(job||(!lab&&state.mode!==2))return;
  dismiss();
  testing=false;
  engine.mode(2);
  sync();
  setScreen("builder");
  lab??=flightLab(engine,plan,state.selected,lastPair,reduced);
  present("lab",true);
}
function settle(retire=false){
  if(!meet || !engine.meet(retire?4:3))return;
  meet=engine.meetBoard();
  present("podium",true);
}
function play(practice){
  dismiss();
  testing=practice;
  result=null;
  sound.enable(options.audio);
  const tag=$("pilot-tag");
  tag.hidden=!meet;
  if(lab){
    if(!engine.tryLine())return build(false);
    best=null;
  }else if(meet){
    if(!engine.meet(2))return gallery();
    meet=engine.meetBoard();
    const {name,paint}=log.outfits[meet.pilot];
    tag.textContent=name;
    tag.style.setProperty("--coat",paint[0]);
  }else{
    engine.mode(learning?3:1);
    best=practice||learning?null:store.record(store.signature(engine));
    engine.ghost(best?store.unpack(best.path):new Uint8Array());
  }
  sync();
  setScreen("race");
  input.reset(lab?.report.yaw??plan[state.safe].turn*Math.PI/2);
  followY=state.feet[1];
  raceHud(state,testing,options,input.camera().yaw,learning,index>=4,job,lab);
}
function action(id,v){
  repaint=true;
  const n=Number(v);
  if(state.mode===2&&editor.action(id,v))return;
  // Keep handoff screens stable through delayed input from the previous pilot.
  if(meet && state.complete && ["pause","reset","restart","help"].includes(id))return;
  switch(id){
    case "party":
      if(state.mode===0 && !meet)return present(id);
      break;
    case "party-start":
      if(pages.at(-1)!=="party")return;
      if(engine.meet(1,Number($("party-count").value),Number($("party-rule").value))){
        meet=engine.meetBoard();
        return play(false);
      }
      return toast("Could not start a match on this course.");
    case "next-pilot":
      if(meet?.pilot>=0 && pages.at(-1)==="podium")return play(false);
      break;
    case "another-round":
      if(pages.at(-1)==="podium" && engine.meet(5)){
        meet=engine.meetBoard();
        return play(false);
      }
      break;
    case "retire":case "leave-meet":
      if(meet)return present(id);
      break;
    case "retire-pilot":
      if(pages.at(-1)==="retire")return settle(true);
      break;
    case "school":
      if(index!==0||state.mode!==0)return;
      lesson(true);
      return play(false);
    case "start-race":
      lesson(false);
      return play(false);
    case "play": return play(false);
    case "pause": return present("pause",true);
    case "outfit":case "logbook":
      return pages.at(-2)===id?close():present(id);
    case "chapter":
      if(pages.at(-1)==="club"&&(n===0||n===1)){
        chapter=n;
        present("club",true);
        dialog.querySelector('[data-act="chapter"][data-v="'+chapter+'"]').focus();
      }
      return;
    case "job":
      if(job&&!saved)return present("unsaved");
      return openJob(n);
    case "reset-job":
      pendingJob=job.id;
      return present("reset-job");
    case "reset-confirm":return openJob(pendingJob,true);
    case "copy-job":
      if(!job)return;
      engine.load(engine.save());
      return fresh();
    case "club":case "settings":case "help":case "file":case "rename":case "create":
      return present(id);
    case "library":return present(id,true);
    case "close":return close();
    case "suit":
      if(!log.unlocked(n))return;
      options.outfit=n;
      store.write("preferences",options);
      applyOptions();
      return close();
    case "trail":return bundled(n);
    case "tour":return bundled(lastCard[n]);
    case "next":return bundled(index+1);
    case "pick":case "edit-world":return local(worlds.find(w=>w.id===n),id==="edit-world");
    case "remove":
      removed=worlds.find(w=>w.id===n);
      return present("remove");
    case "delete-world":
      if(!store.deleteWorld(worlds,removed.id))return toast("This browser could not update your library.");
      if(removed.id===worldID)bundled(0);
      return present("library",true);
    case "remix":
      if(index>=0){
        engine.rename(engine.name()+" remix");
        return fresh();
      }
      return build(true);
    case "jobs":case "home":
      if(state.mode===2||job){
        save();
        if(!saved)return present("unsaved");
      }
      return leave(id==="jobs");
    case "leave":return leave(false);
    case "lab":return examine();
    case "lab-speed":return lab.toggleSpeed();
    case "lab-done":return build(false);
    case "lab-move":{
      const target=lab.pair.to;
      build(false);
      return editor.adjust(target);
    }
    case "lab-fly":case "test":return play(true);
    case "back-edit":return lab?examine():build(false);
    case "save":
      save();
      return toast(saved?"Saved in this browser.":"Download a copy to keep your changes.");
    case "download":return store.download(engine);
    case "upload":return $("upload").click();
    case "restart":return play(testing);
    case "face":
      if(active()&&state.mode===1&&!state.complete)input.face(state);
      break;
    case "try-stops":
      if(!active() || state.mode!==1 || learning || lab || state.complete || !state.recovery || options.edgeStops)return;
      options.edgeStops=true;
      if(!store.write("preferences",options))toast("Edge stops on for this visit.");
      else if(state.recovery!==1)toast("Edge stops on");
      return;
    case "reset":
      dismiss();
      engine.recover();
      sync();
      followY=state.feet[1];
      input.reset(lab?.report.yaw??plan[state.safe].turn*Math.PI/2);
      sound.cue(11);
      return toast(returnNotice(state,lab));
  }
}

function bind(){
  const api={active,action,save,sync,toast,state:()=>state,pads:()=>plan,job:()=>job};
  editor=createEditor(engine,canvas,api);
  input=controls(canvas,api,editor,options);
  document.addEventListener("click",e=>{
    const node=e.target.closest("[data-act]");
    if(node&&!node.disabled)action(node.dataset.act,node.dataset.v);
  });
  dialog.addEventListener("cancel",e=>{e.preventDefault();close();});
  dialog.addEventListener("click",e=>{if(e.target===dialog)close();});
  dialog.addEventListener("change",e=>{
    const node=e.target;
    if(lab&&node.id.startsWith("lab-")){
      lab.change(node.id);
      repaint=true;
      return;
    }
    if(node.id==="party-rule"){
      $("party-hint").hidden=node.value==="0";
      $("sprint-hint").hidden=node.value==="1";
    }
    if(node.id==="party-count"){
      [...$("team").children].forEach((pilot,id)=>{pilot.hidden=id>=Number(node.value);});
    }
    if(node.id==="template")$("seed-field").hidden=node.value!=="1";
    if(Object.hasOwn(options,node.id)){
      options[node.id]=node.type==="checkbox"?node.checked:Number(node.value);
      if(node.id==="audio")sound.enable(options.audio);
      store.write("preferences",options);
      applyOptions();
    }
  });
  dialog.addEventListener("submit",e=>{
    e.preventDefault();
    const form=new FormData(e.target);
    const name=String(form.get("name")).trim();
    if(!name)return toast(errors[7]);
    if(e.target.id==="new-form"){
      const template=Number(form.get("template"));
      if(template===2)engine.load(engine.save());
      else engine.open(template===0?4:5,Number(form.get("seed")));
      const code=engine.rename(name);
      if(code)return toast(errors[code]);
      engine.edit("theme",Number(form.get("new-theme")));
      // A new course starts with a clean edit history, even when copied.
      engine.load(engine.save());
      fresh();
    }else if(e.target.id==="rename-form"){
      const code=engine.rename(name);
      if(code)return toast(errors[code]);
      dismiss();
      editor.commit(0);
    }
  });
  $("upload").addEventListener("change",async e=>{
    const file=e.target.files[0];
    e.target.value="";
    if(!file)return;
    if(file.size>4096)return toast("This file is too large for a Kiteyard course.");
    try{
      const data=new Uint8Array(await file.arrayBuffer());
      if(!["create","library"].includes(pages.at(-1)))return;
      const code=engine.load(data);
      if(code)return toast(errors[code]);
      fresh();
    }catch{toast("Could not read the selected course.");}
  });
  addEventListener("resize",()=>{repaint=true;});
  addEventListener("pagehide",()=>{if(state.mode===2)save();});
  canvas.addEventListener("webglcontextlost",e=>{
    e.preventDefault();
    if(state.mode===1&&active())present("pause",true);
    running=false;
    toast("Waiting for graphics to recover…");
  });
  canvas.addEventListener("webglcontextrestored",()=>{
    render=renderView(canvas,engine);
    running=true;
    repaint=true;
    requestAnimationFrame(frame);
  });
}

function resize({density,limit}){
  const dpr=Math.min(devicePixelRatio,density,limit/Math.max(innerWidth,innerHeight));
  const w=Math.max(1,Math.round(innerWidth*dpr)),h=Math.max(1,Math.round(innerHeight*dpr));
  if(canvas.width!==w||canvas.height!==h){
    canvas.width=w;canvas.height=h;
    repaint=true;
  }
}
function rig(dt){
  const aspect=canvas.width/canvas.height;
  const portrait=state.mode===0?innerWidth<=innerHeight:aspect<.90;
  const [x,y,z]=state.feet;
  if(state.mode===2)return lab?{rig:lab.rig(),chart:true}:editor.view();
  if(state.mode===0){
    const arc=reduced.matches?0:Math.sin(elapsed*.29)*.035;
    // Keep the courier above the poster on short phones.
    const compact=Math.max(0,Math.min(1,(740-innerHeight)/170));
    return {rig:{
      target:portrait?[x,y+.07-.78*compact,z-.48]:[x-1.03*aspect,y+1.07-.13*compact,z-.63],
      yaw:-.285+arc,pitch:portrait?.21:.162,radius:portrait?5.29+3.35*compact:5.11+.12*compact,fov:portrait?68:53
    }};
  }
  const {yaw,pitch,radius}=input.camera();
  const lead=portrait?1.35:1.63;
  if(Math.abs(y-followY)>5||state.event===11)followY=y;
  followY+=(y-followY)*(1-Math.exp(-9*dt));
  return {rig:{
    target:[x+Math.sin(yaw)*lead,followY+1.03,z-Math.cos(yaw)*lead],
    yaw,pitch,radius:portrait?radius*1.08:radius,fov:portrait?70:58
  }};
}
function simulate(dt){
  if(state.mode===2){input.read(dt);return;}
  if(state.mode!==1)return;
  const previousFlag=state.passed;
  const controls=input.read(dt);
  // Only the practice clock slows. Turning and menus stay responsive.
  if(lab?.slow&&!state.complete)controls[0]*=.5;
  engine.advance(...controls,Number(options.edgeStops));
  state=engine.state();
  state.steering=!!(controls[1]||controls[2]);
  if(job)job=engine.repairStatus();
  if(state.event)sound.cue(state.event,state.lastBell);
  if(state.event===11)input.reset(lab?.report.yaw??plan[state.safe].turn*Math.PI/2);
  raceHud(state,testing,options,input.camera().yaw,learning,index>=4,job,lab);
  if(meet && state.passed>previousFlag){
    const split=engine.split();
    if(split!==null)toast(splitNotice(split,state.passed));
  }
  if(state.complete && !result){
    result=meet || (testing&&!job) ? {} : log.finish(state,learning,job);
    input.stop();
  }
  if(state.complete&&state.celebration>=.95){
    if(meet)settle();
    else present("finish",true);
  }
}

function frame(now){
  if(!running)return;
  try{
    const dt=Math.min(.2,Math.max(0,(now-lastFrame)/1000));
    lastFrame=now;
    input.poll(dt);
    const choice=state.mode===0?Math.min(options.quality,2):options.quality;
    const preview=lab&&pages.at(-1)==="lab"&&!reduced.matches;
    const graphics=budget(now,choice,(active()||preview)&&!document.hidden);
    if(preview)repaint=true;
    resize(graphics);
    if(active()){
      simulate(dt);
      const animating=state.mode===1||state.mode===2||(!reduced.matches&&now-lastPaint>33);
      if(animating)repaint=true;
    }
    if(repaint){
      if(active()||preview)elapsed+=Math.min(.20,Math.max(0,now-lastPaint)/1000);
      lastPaint=now;
      const camera=rig(dt);
      const view=render(state,elapsed,{...camera,quality:graphics.quality});
      if(measure){
        const detail={...engine.counters(),timestamp:now,quality:graphics.quality,
          surface:[canvas.width,canvas.height],seconds:state.seconds,mode:state.mode,
          position:[...state.feet],speed:[...state.velocity],count:state.length,
          flags:state.passed,ribbons:state.collected,revision:state.revision,
          falls:state.falls,safe:state.safe,ground:state.ground,complete:state.complete,
          gliding:state.gliding,learning,event:state.event,outfit:state.outfit,
          edgeYaw:state.edgeYaw,recovery:state.recovery,edgeStops:options.edgeStops,
          bells:state.bells,bridges:state.bridges,active:state.active,lastBell:state.lastBell,
          lift:state.lift,lab:lab?{...lab.pair,...lab.report}:null,
          meet:meet?{pilot:meet.pilot,leader:meet.leader,round:meet.round}:null,
          repair:job?{id:job.id,used:job.used,installed:job.installed,certified:job.certified}:null,
          pads:state.mode===1?plan.map(p=>({...p})):null,
          selection:state.mode===2 && state.selected>=0 ? {...plan[state.selected]} : null,
          view:{eye:view.eye,ahead:view.ahead,across:view.across,above:view.above,lens:view.lens}};
        canvas.dispatchEvent(new CustomEvent("kiteyard-frame",{detail}));
      }
      repaint=false;
    }
    requestAnimationFrame(frame);
  }catch(error){fail(error);}
}
function fail(error){
  running=false;
  if(dialog.open)dialog.close();
  document.body.dataset.screen="loading";
  $("status").textContent=error.message||"Kiteyard could not start.";
  console.error(error);
}
try{
  engine=await createEngine();
  log=pilotLog(engine);
  if(!log.unlocked(options.outfit))options.outfit=0;
  render=renderView(canvas,engine);
  decorate();
  bind();
  applyOptions();
  running=true;
  bundled(0);
  frame(performance.now());
}catch(error){fail(error);}
