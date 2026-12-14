import { button, card, clock, esc, icon, plural, postcard } from "./art.js";
import { partySetup, results, confirmPartyAction } from "./meet.js";
import { themes, trails, tours } from "./engine.js";
import { channels, warning } from "./bells.js";
import { board, confirmReset, jobMenu, finishJob, advice } from "./repairs.js";

const $=id=>document.getElementById(id);

export function decorate(){
  document.querySelectorAll("[data-icon]").forEach(node=>node.innerHTML=icon(node.dataset.icon));
  $("flags").innerHTML=icon("flag")+"<b></b>";
  $("ribbons").innerHTML=icon("ribbon")+"<b></b>";
}
export function cover(name,state,index,best,log){
  const tour=Number(index>=4);
  const list=$("cards");
  if(list.dataset.tour!==String(tour)){
    list.dataset.tour=String(tour);
    list.innerHTML=log.tour(tour).map((_,i)=>card(i+tour*4)).join("");
    list.scrollLeft=0;
  }
  $("club").title="Repair Club · "+log.badges.filter(Boolean).length+"/"+log.badges.length;
  $("club").classList.toggle("passed",log.unlocked(9)||log.unlocked(10));
  [...$("collections").querySelectorAll("[data-act=tour]")].forEach((button,i)=>{
    button.setAttribute("aria-pressed",String(i===tour&&index>=0));
    button.title=tours[i]+" · "+log.finished(i)+"/4";
  });
  $("course-name").textContent=name;
  $("school").hidden=index!==0;
  $("school").classList.toggle("passed",log.unlocked(4));
  $("booklet").hidden=index<0;
  $("difficulty").textContent=index<0?"My world":["Easy","Medium",tour?"Hard":"Medium","Expert"][index%4];
  $("difficulty").dataset.level=String(index<0?3:[0,1,1,2][index%4]);
  $("personal").innerHTML=best?icon("clock")+clock(best.seconds):"";
  $("badges").innerHTML='<span>'+icon("flag")+plural(state.flags,"flag")+'</span><span>'+
    icon("ribbon")+plural(state.ribbons,"ribbon")+'</span>';
  $("remix-label").textContent=index<0?"Edit":"Remix";
  [...list.children].forEach(card=>{
    const i=Number(card.dataset.v);
    const {result}=log.routes[i];
    card.setAttribute("aria-pressed",String(i===index));
    const status=result?.clean?"Clean flight":result?"Finished":"Course 0"+(i%4+1);
    card.querySelector("small").textContent=status;
    card.setAttribute("aria-label",trails[i]+", "+status);
    card.classList.toggle("clean",!!result?.clean);
  });
  // Moving on from a race or the log can select a card beyond the scroll area.
  const row=$("cards"), selected=row.children[index%4];
  if(selected && row.scrollWidth>row.clientWidth){
    const item=selected.getBoundingClientRect(), track=row.getBoundingClientRect();
    if(item.left<track.left||item.right>track.right){
      row.scrollLeft+=item.left-track.left+(item.width-track.width)/2;
    }
  }
}

const messages=["","","","Paper is tearing!","Speed boost","Ride the updraft","Spring jump",
  "Ribbon collected","Find the earlier flag","Reach all the flags first","Checkpoint reached","","","Wind hoop · wings refilled!"];
let timer=0;
export function toast(text){
  const dialog=$("dialog");
  if(dialog.open){
    $("warning").textContent=text;
    // A full library can push the import result below the fold.
    dialog.scrollTop=dialog.scrollHeight;
    return;
  }
  clearTimeout(timer);
  $("toast").textContent=text;
  $("toast").classList.add("visible");
  timer=setTimeout(()=>$("toast").classList.remove("visible"),1750);
}

export function returnNotice(state,lab){
  if(lab)return "Back at takeoff";
  return state.passed ? "Back at flag "+state.passed : "Back at the start";
}

// Leave the cue up until the pilot moves. Announce only changes so the
// screen reader never has to keep up with the simulation clock.
function edgeCue(state,options,pad,yaw,available){
  const card=$("edge-cue"), arrow=$("edge-arrow"), enable=$("try-stops");
  const held=options.edgeStops&&state.edgeYaw!==null;
  card.hidden=!available||state.complete||(!held&&!state.recovery);
  if(card.hidden)return;
  const jump=pad?"A":options.touch?"↑":"Space";
  const release=pad?"Release the stick":options.touch?"Lift your thumb":"Release movement keys";
  const show=(id,text)=>{
    if($(id).textContent!==text)$(id).textContent=text;
  };
  arrow.hidden=!held;
  enable.hidden=held||options.edgeStops;
  if(!enable.hidden)show("try-stops",(pad?"L3 · ":options.touch?"":"B · ")+"Try edge stops");
  let title,detail;
  if(held){
    arrow.style.transform="rotate("+(state.edgeYaw-yaw-Math.PI*.5)+"rad)";
    title=state.steering?release:"Tap "+jump+" to hop";
    detail=state.steering?"Then tap "+jump+" to hop.":"Steer for a longer jump.";
  }else if(state.recovery===1){
    title=options.edgeStops?"Edge stops on":"Jump before the edge";
    detail=options.edgeStops?"Move to a ledge, then let go.":"Keep moving as you tap "+jump+".";
  }else if(state.recovery===2){
    title="Open your wings";
    detail=options.tapGlide?"Tap "+jump+" once. A second tap folds your wings.":"Hold "+jump+" as you fall to glide.";
  }else if(state.recovery===3){
    title="Aim for the landing";
    detail="Steer in the air. "+(options.tapGlide?"Tap "+jump+" again":"Release "+jump)+" to drop.";
  }else{
    title="Keep moving";
    detail="Leave paper quickly. Steer after a boost or spring.";
  }
  show("edge-title",title);
  show("edge-step",detail);
}

function coach(state,touch,learning,pad,tapGlide){
  const card=$("lesson"),race=$("race");
  card.hidden=!learning||state.complete;
  if(card.hidden){
    if(race.dataset.cue)delete race.dataset.cue;
    return;
  }
  function hint(step,title,info,cue=""){
    const show=(id,text)=>{
      if($(id).textContent!==text)$(id).textContent=text;
    };
    show("lesson-number",step+"/3");
    show("lesson-title",title);
    show("lesson-step",info);
    if(race.dataset.cue!==cue)race.dataset.cue=cue;
  }
  const walk=pad?"Push the left stick forward.":touch?"Push the stick straight up.":"Hold W to walk forward.";
  const [_,height,z]=state.feet;
  if(height<-.4)return hint(state.passed?3:2,"Try again",
    state.passed?"Your flag saved this spot.":"Wait at the edge before jumping.");
  if(!state.passed){
    if(state.ground<0)return hint(2,"Aim for the flag","Keep moving forward.");
    if(z>14.2)return hint(1,"Walk through the ribbon",walk,"walk");
    return hint(2,"Jump to the flag",
      pad?"Stick forward. Tap A once.":touch?"Keep the stick up. Tap ↑ once.":"Keep W down. Tap Space once.","jump");
  }
  if(state.gliding)return hint(3,"Wings open!",tapGlide?"Keep moving forward.":"Keep holding both controls.","jump");
  if(state.ground>=0&&z>3.2)return hint(3,"Walk to the edge",walk,"walk");
  return hint(3,"Glide to the arch",
    tapGlide?"Jump once, then keep moving forward.":pad?"Stick forward. Hold A until you land.":
    touch?"Stick up. Hold ↑ until you land.":"Hold W and Space until you land.","jump");
}

export function raceHud(state,test,options,angle,learning,wind,job,lab){
  if($("race").classList.contains("in-lab")!==!!lab){
    $("race").classList.toggle("in-lab",!!lab);
    $("onboard").classList.remove("jump-cue");
    $("flags").hidden=$("ribbons").hidden=!!lab;
    const face=lab?"Face the target":"Turn toward the next flag or finish";
    const back=$("back-edit");
    const text=lab?"Lab":"Editor";
    if(back.lastChild.nodeValue!==text)back.lastChild.nodeValue=text;
    back.title=lab?"Back to Flight Lab":"Back to editor";
    $("route").title=face+" (F)";
  }
  const restart=$("race").querySelector('[data-act="reset"]');
  const reset=lab?"Return to takeoff":state.passed?"Return to flag "+state.passed:"Return to start";
  if(restart.getAttribute("aria-label")!==reset){
    restart.setAttribute("aria-label",reset);
    restart.title=reset+" (R)";
  }
  $("back-edit").hidden=!test;
  channels(state);
  $("time").textContent=lab?(lab.slow?"½ speed":"Practice"):job?job.used+"/"+job.budget+" used":learning?"Lesson":clock(state.seconds);
  $("flags").lastElementChild.textContent=state.passed+"/"+state.flags;
  $("ribbons").lastElementChild.textContent=state.collected+"/"+state.ribbons;
  const prompt=$("onboard");
  const pad=document.body.hasAttribute("data-pad");
  coach(state,options.touch,learning,pad,options.tapGlide);
  edgeCue(state,options,pad,angle,!learning&&!lab);
  const ready=lab&&!lab.report.lift&&!state.complete&&state.ground===lab.pair.from;
  prompt.hidden=learning||!$("edge-cue").hidden||(!ready&&state.seconds>.01);
  if(!prompt.hidden&&lab){
    const jump=ready&&lab.atRing(state);
    prompt.classList.toggle("jump-cue",jump);
    prompt.textContent=lab.guide(true,pad,options.touch,options.tapGlide,jump);
  }else if(!prompt.hidden&&job){
    const key=pad?"A":options.touch?"↑":"Space";
    const cue=(options.tapGlide?"Tap ":"Hold ")+key+" at each edge.";
    prompt.textContent=(job.remaining?"Parts missing. You can still practice.":
      advice(job.id))+" "+cue;
  }else if(!prompt.hidden&&state.bridges){
    prompt.textContent=warning(state)||"Land on a bell to open bridges with its number.";
  }else if(!prompt.hidden&&options.edgeStops){
    prompt.textContent="Edge stops on. Walk to a ledge, let go, then tap "+(pad?"A":options.touch?"↑":"Space")+" to hop.";
  }else if(!prompt.hidden&&options.tapGlide){
    prompt.textContent=(wind?"Jump at the edge. ":"")+"Tap "+(pad?"A":options.touch?"↑":"Space")+" to jump and glide. Tap again to fold.";
  }else if(!prompt.hidden&&pad){
    prompt.textContent=wind?"Jump at the edge. Hold A to glide through the hoops.":"Left stick moves · Hold A to glide · X faces flag";
  }else if(!prompt.hidden&&wind){
    prompt.textContent=options.touch?"Jump at the edge. Hold ↑ to glide through the hoops.":"Jump at the edge. Hold Space to glide through the hoops.";
  }else if(!prompt.hidden)prompt.innerHTML=options.touch?
    "Move with the stick. Hold ↑ to jump and glide.":
    "<span><kbd>WASD</kbd> Move</span><span><kbd>Space</kbd> Jump · hold to glide</span><span>Drag to look</span>";
  const direction=Math.atan2(state.marker[0]-state.feet[0],state.feet[2]-state.marker[2])-angle;
  $("route").firstElementChild.style.transform="rotate("+(direction-Math.PI*.5)+"rad)";
  $("route").lastElementChild.textContent=lab?"Face "+lab.target:state.passed===state.flags?"Face finish":"Face flag "+(state.passed+1);
  $("route").hidden=state.complete||learning;
  const tide=$("tide");
  tide.hidden=!state.lift||state.complete||(!prompt.hidden&&lab);
  if(!tide.hidden){
    const {level,rising}=state.lift;
    const phrase=level>.93?"High tide":level<.07?"Low tide":
      rising?level>.51?"Jump higher!":"Rising":"Going down";
    tide.dataset.up=String(rising);
    tide.dataset.launch=String(level>.51&&(rising||level>.93));
    tide.querySelector("progress").value=level;
    if(tide.lastElementChild.textContent!==phrase)tide.lastElementChild.textContent=phrase;
  }
  $("air").hidden=learning||state.ground>=0||state.complete;
  $("air").querySelector("progress").value=state.wind;
  $("flash").style.opacity=state.flash*1.1;
  if(state.event===14){
    const label="Bell "+(state.lastBell+1);
    toast(label+(state.bridges&(1<<state.lastBell)?" · Bridge open":" · Ring!"));
  }else if(state.event===11)toast(returnNotice(state,lab));
  else if(messages[state.event])toast(messages[state.event]);
}

function wardrobe(log,current,tour){
  const suit=({name,paint:[coat,trim]},i)=>{
    const hint=log.requirement(i);
    const active=current===i;
    return '<button data-act="suit" data-v="'+i+'" class="livery'+(active?" active":"")+
      '" aria-pressed="'+active+'" '+(hint?"disabled":"")+'>'+
      '<b style="background:linear-gradient(125deg,'+coat+' 55%,'+trim+' 56%)"></b>'+
      '<span>'+name+(hint?'<small>'+hint+'</small>':"")+'</span>'+
      (active?icon("check"):hint?icon("lock"):"")+'</button>';
  };
  const buttons=log.outfits.map(suit);
  return '<div class="columns">'+buttons.slice(0,4).join("")+'</div>'+
    '<h3 class="reward-title">Flight rewards</h3>'+buttons.slice(4).join("")+
    button("logbook",tours[tour]+" · "+log.finished(tour)+"/4","navy","book");
}

function passport(log,tour){
  const routes=log.tour(tour).map(({name,total,result},position)=>{
    const i=position+tour*4;
    const note=result?result.ribbons+"/"+total+" ribbons"+(result.clean?" · Clean flight":""):"No time yet";
    return '<button class="flight-row" data-act="trail" data-v="'+i+'">'+
      '<span class="postcard">'+postcard(i)+(result?.clean?'<i>'+icon("check")+'</i>':"")+'</span>'+
      '<span class="flight-info">'+name+'<small>'+note+'</small></span>'+
      (result?'<time>'+clock(result.seconds)+'</time>':icon("arrow"))+'</button>';
  }).join("");
  return '<div class="flight-total">'+icon(tour?"hoop":"wing")+'<div><h3>'+tours[tour]+
    ' · '+log.finished(tour)+'/4</h3><small>'+plural(log.clean(tour),"clean flight")+'</small></div></div>'+
    '<p>Collect every ribbon and finish without falling or resetting to earn a gold seal.</p>'+
    routes+button("outfit","Pilot colors","navy","helmet")+
    button("tour","Browse "+tours[1-tour],"outline",tour?"flag":"hoop",1-tour);
}

export function modal(page,context){
  const {state,name,index,test,learning,options,worlds,result,removed,log,job,pendingJob,chapter,meet,lab}=context;
  const prize=result?.earned?.length?
    button("outfit","New colors · "+result.earned.join(" and "),"prize","helmet"):"";
  const dismiss=button("close","Resume","primary","play");
  const select=(id,label,list,value) => '<label>'+label+'<select id="'+id+'" name="'+id+'">'+
    list.map((item,i)=>'<option value="'+i+'" '+(i===value?"selected":"")+'>'+esc(item)+'</option>').join("")+
    '</select></label>';
  const check=(id,label)=>'<label class="line">'+label+'<input type="checkbox" id="'+id+'" '+(options[id]?"checked":"")+'></label>';
  const text=value=>'<label>World name<input type="text" maxlength="28" required name="name" value="'+esc(value)+'"></label>';
  const title={
    lab:"Flight Lab",party:"Pass and play",podium:"Flight board","leave-meet":"End this match?",retire:"Retire this pilot?",
    club:"Repair Club","broken-draft":"Damaged draft","reset-job":"Restart this repair?",
    settings:"Settings",outfit:"Pilot colors",logbook:"Flight log",pause:"Taking a breather",finish:lab?"Target reached!":job?"Repair report":learning?"Ready to race!":"Course complete!",
    help:state.mode===2?"Build your course":"How to fly",create:"Build a world",library:"My worlds",
    file:job?"Repair options":"World options",rename:"Name this world",remove:"Delete this world?",unsaved:"Save a copy first"
  }[page];
  let body;
  if(page==="lab"){
    body=lab.panel();
  }else if(lab&&page==="finish"){
    body='<div class="score"><small>Flight Lab · '+lab.target+'</small><b>'+clock(state.seconds)+'</b></div>'+
      '<p>Keep testing this crossing or return to the editor to try the whole course.</p>'+
      button("back-edit","Back to Flight Lab","primary","arc")+
      button("restart","Try again","outline","restart")+
      button("lab-done","Return to editor","bare","brush");
  }else if(lab&&page==="pause"){
    body='<div class="line"><h3>Flight Lab</h3><span>'+clock(state.seconds)+'</span></div>'+dismiss+
      '<p>'+lab.guide(true,document.body.hasAttribute("data-pad"),options.touch,options.tapGlide)+'</p>'+lab.speed()+
      '<div class="columns">'+button("reset","Retry","outline","restart")+button("settings","Settings","outline","settings")+'</div>'+
      button("back-edit","Back to Flight Lab","navy","arc")+
      button("lab-done","Return to editor","bare","brush");
  }else if(page==="party"){
    body=partySetup(name,state,log);
  }else if(page==="podium"){
    body=results(name,meet,log);
  }else if(page==="leave-meet"||page==="retire"){
    body=confirmPartyAction(page==="retire",meet,log);
  }else if(page==="club"){
    body=board(log,chapter);
  }else if(page==="file"&&job){
    body=jobMenu(job);
  }else if(page==="finish"&&job){
    body=finishJob(job,log,result,prize);
  }else if(page==="broken-draft"||page==="reset-job"){
    body=confirmReset(pendingJob,page==="broken-draft");
  }else if(page==="pause") {
    body='<div class="line"><h3>'+esc(name)+'</h3><span>'+clock(state.seconds)+'</span></div>'+dismiss+
      '<div class="columns">'+button("reset",state.passed?"Flag "+state.passed:"Return to start","outline","restart")+button("restart","Restart","outline","play")+
      button("help","How to fly","outline","help")+button("settings","Settings","outline","settings")+'</div>'+
      (meet?button("retire","Retire this turn","outline","group")+button("leave-meet","End match","bare","home"):
        test?button("back-edit","Return to editor","navy","brush"):button("home","Course gallery","bare","home"));
  }else if(page==="finish"&&learning){
    body='<div class="score"><small>Flight school</small><b>Wings earned!</b></div>'+
      '<p>You reached the flag and glided to the arch. In a race, flags save your place.</p>'+
      (options.edgeStops?'<p>Edge stops are on. Let go at a ledge and tap Jump for a short hop.</p>':
        '<p>Jump before the edge, or turn on <b>Stop at edges</b> in Settings for a one-handed hop.</p>')+
      prize+button("start-race","Race Sunfish Pier","primary","play")+
      button("restart","Practice again","outline","restart")+
      button("home","Course gallery","bare","home")+
      (result?.saved===false?"<small>Your colors are available until you leave this page.</small>":"");
  }else if(page==="finish"){
    body='<div class="score"><small>'+(test?"Playtest":result?.faster?"New personal best":"Finish time")+
      '</small><b>'+clock(state.seconds)+'</b></div><div class="line"><span>'+state.collected+'/'+plural(state.ribbons,"ribbon")+
      '</span><span>'+state.passed+'/'+plural(state.flags,"flag")+'</span><span>'+plural(state.falls,"return")+'</span></div>'+
      prize+(test?button("back-edit","Return to editor","primary","brush"):
        index>=0&&index%4<3?button("next","Next course","primary","arrow"):"")+
      (!test&&index>=0?button("logbook","Flight log","outline","book"):"")+
      button("restart","Race again","outline","restart")+button("home","Course gallery","bare","home")+
      (result?.saved===false?"<small>Your record could not be saved in this browser.</small>":"");
  }else if(page==="settings"){
    body=select("quality","Graphics",["Fast · no shadows","Balanced","Full","Auto · adapt to speed"],options.quality)+
      check("audio","Sound effects")+check("ghost",meet?"Show the leading replay":"Race your fastest replay")+
      check("touch","Touch controls")+check("tapGlide","Glide after a tap")+
      check("edgeStops","Stop at edges")+
      '<small>Walk to an edge, let go, then tap Jump to hop. Steer for longer jumps. Paper and boosts keep moving.</small>'+
      check("contrast","High contrast controls")+button("help","Controls","outline","help")+button("close","Done","primary","check");
  }else if(page==="outfit"){
    body=wardrobe(log,options.outfit,Number(index>=4));
  }else if(page==="logbook"){
    body=passport(log,Number(index>=4));
  }else if(page==="create"){
    body='<form id="new-form">'+text("My skyway")+select("template","Starting point",["Blank yard","Generated trail","Copy this course"],0)+
      '<label hidden id="seed-field">Seed<input type="number" min="0" max="4294967295" step="1" name="seed" value="'+
      crypto.getRandomValues(new Uint32Array(1))[0]+'"></label>'+select("new-theme","Scenery",themes,state.theme)+
      '<button type="submit" class="primary">'+icon("brush")+'Start building</button></form>'+
      button("upload","Import a .kite file","outline","upload");
  }else if(page==="library"){
    body=worlds.length?'<div class="stack">'+worlds.map(world=>'<div class="line row"><div><b>'+esc(world.name)+
      '</b><small>'+esc(world.length)+' pieces</small></div>'+
      button("pick","Open","bare icon-only","play",world.id)+button("edit-world","Edit","bare icon-only","brush",world.id)+
      button("remove","Delete","bare icon-only danger","delete",world.id)+'</div>').join("")+'</div>':
      '<p>Your saved courses will appear here. Build a new one or start with a copy of a course in the gallery.</p>';
    body+=button("create","Build a world","primary","plus")+button("upload","Import a .kite file","outline","upload");
  }else if(page==="remove"){
    body='<p>This removes <b>'+esc(removed?.name)+'</b> from this browser. Files you exported stay on your device.</p>'+
      button("delete-world","Delete this world","primary","delete")+button("library","Keep world","outline",null);
  }else if(page==="file"){
    const links=state.bridges||state.bells;
    body='<h3>'+esc(name)+'</h3><p>Changes save in this browser. Download a file to keep a backup or pass a course to a friend.</p>'+
      (links?'<small>Open this file in a version of Kiteyard with Bells and Bridges.</small>':"")+
      button("download","Download .kite","primary","download")+button("save","Save now","outline","save")+
      button("lab","Flight Lab","navy","arc")+
      '<div class="columns">'+button("rename","Rename","outline","brush")+button("help","Editor guide","outline","help")+'</div>'+
      button("home","Course gallery","bare","home");
  }else if(page==="unsaved"){
    body='<p>Browser storage is unavailable. Download your work before leaving the editor.</p>'+
      button("download","Download .kite","primary","download")+button("close","Keep editing","outline","brush")+
      button("leave","Leave without saving","bare danger",null);
  }else if(page==="rename"){
    body='<form id="rename-form">'+text(name)+'<button class="primary" type="submit">'+icon("check")+'Save name</button></form>';
  }else if(page==="help"){
    body=state.mode===2?
      '<p>Pick a platform from the bottom tray, then tap the grid to place copies. Use the pointer tool to choose or drag a piece.</p>'+
      '<p>Open Properties for size, height, paint, rotation and optional ribbons. Shuttle paths need room on both sides.</p>'+
      '<p>Choose Tide lift or press T. The floor moves two units above and below the chosen height. Rotate to change when it rises.</p>'+
      (job?"":'<p>Choose Bell with B or Bridge with Shift + B. Match their paint numbers in Properties. C changes number. Dotted lines show the links.</p>')+
      '<p>Choose Hoop or press J. Set its center three units above takeoff and four or five units beyond the edge. Rotate it to face the gap.</p>'+
      '<p>Scenery opens the balloon, koi and windmill kit. These decorations let racers pass through. Tap Platforms to return.</p>'+
      '<p>Add flags in the order racers should visit them. Use Earlier and Later to change the route. Test starts a practice flight.</p>'+
      (job?"":'<p>Flight Lab lets you rehearse a crossing. Press L or use the arc button. Choose a takeoff and target, then try the move from the gold ring.</p>')+
      '<h3>Grid controls</h3>'+
      '<p>On a keyboard, choose a piece with 1 to 0 or J for a hoop. Move with arrows and press Enter to build. Page Up and Page Down step through pieces. The bracket keys change width, or depth with Shift.</p>'+
      '<p>On a controller, A previews a deck. Choose a piece with the shoulders, move with the left stick or direction pad, rotate with X and adjust height with the triggers. A confirms and B cancels. Click either stick to select an existing piece. Rotate the view with the right stick. View undoes an edit, Menu opens world options and Y starts a test.</p>'+
      '<p>Pan with Shift and drag or WASD. Orbit with right drag. Scroll to zoom. F frames the course. Q and E adjust height. Ctrl or ⌘ with Z undoes an edit.</p>':
      '<p>Reach the flags in order, then land under the checkerboard finish. Golden kite ribbons are optional.</p>'+
      '<p>Move with WASD, the arrow keys or the stick. Tap Space or ↑ to jump. Keep holding through the descent to glide. Land to refill your wings.</p>'+
      '<p>Tap the arrow at the top or press F to face the next flag or finish. Drag the view or press Q and E to turn. Press R to return to your last flag, Shift and R to restart, and Escape to pause.</p>'+
      '<p>Jump through a striped hoop to catch another gust. Release movement after the ring to land nearby, or keep gliding across a longer gap.</p>'+
      '<p>Ride a Tide lift up and jump as its meter turns gold to reach a high ledge.</p>'+
      '<p>Land on a numbered bell to open its bridges. Check marks show the open numbers. Falling keeps them open. Restarting closes them.</p>'+
      '<p>Springs and updrafts lift you. Arrows add speed. Leave the paper pads before they tear.</p>';
    if(state.mode!==2)body+='<h3>Standard controller</h3>'+
      '<p>Left stick moves, right stick looks. A jumps and glides. X faces the next flag. Y returns to a checkpoint. The shoulders zoom. Menu pauses.</p>'+
      '<p>Use the direction pad to choose a control. Press the bottom button (A) to open it and the right button (B) to go back. In the gallery, Y opens Flight school on Sunfish Pier and X remixes the course.</p>'+
      '<h3>Stop at edges</h3><p>In Settings, turn on edge stops to wait at a ledge. Release the stick or movement keys, then tap Jump to hop in the direction of the arrow. Steer to go farther. Paper tears and boosts still launch. Flight school and Flight Lab keep their own rules.</p>'+
      '<h3>Glide after a tap</h3><p>Turn this on in Settings to glide from one tap of the jump button. Tap again to fold your wings. Landing, pausing and losing focus clear the glide.</p>';
    if(job&&state.mode===2)body='<h3>Repair Club</h3>'+
      '<p>Use only the pieces in your repair kit. Tap Hint or press Enter or A for a suggested spot. Adjust the preview, then place your part. Space or Y tests your course.</p>'+body;
    body+=button("close","Got it","primary","check");
  }
  const dialog=$("dialog");
  dialog.classList.toggle("flight-lab",page==="lab");
  dialog.querySelector("h2").textContent=title;
  $("content").innerHTML=body;
  $("warning").textContent="";
  if(!dialog.open)dialog.showModal();
  dialog.scrollTop=0;
}
