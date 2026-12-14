import { button, card, clock, esc, icon } from "./art.js";
import { themes, trails } from "./engine.js";

const $=id=>document.getElementById(id);
const tones=["Coral","Mint","Orchid","Marigold"];
const pairs=[["#ff5c49","#ffc42e"],["#10bdae","#99f266"],["#8053e6","#ff81ac"],["#ffb320","#2a85db"]];
const plural=(n,name)=>n+" "+name+(n===1?"":"s");

export function decorate(){
  document.querySelectorAll("[data-icon]").forEach(node=>node.innerHTML=icon(node.dataset.icon));
  $("cards").innerHTML=trails.map((_,i)=>card(i)).join("");
  $("flags").innerHTML=icon("flag")+"<b></b>";
  $("ribbons").innerHTML=icon("ribbon")+"<b></b>";
}
export function cover(name,state,index,best){
  $("course-name").textContent=name;
  $("difficulty").textContent=index<0?"My world":["Easy","Medium","Medium","Expert"][index];
  $("difficulty").dataset.level=String(index<0?3:[0,1,1,2][index]);
  $("personal").innerHTML=best?icon("clock")+clock(best.seconds):"";
  $("badges").innerHTML='<span>'+icon("flag")+plural(state.flags,"flag")+'</span><span>'+
    icon("ribbon")+plural(state.ribbons,"ribbon")+'</span>';
  $("remix-label").textContent=index<0?"Edit":"Remix";
  [...$("cards").children].forEach((card,i)=>card.setAttribute("aria-pressed",String(i===index)));
}

const messages=["","","","Paper is tearing!","Speed boost","Ride the updraft","Spring jump",
  "Ribbon collected","Find the earlier flag","Reach all the flags first","Checkpoint reached","Back at checkpoint",""];
let timer=0;
export function toast(text){
  if($("dialog").open){$("warning").textContent=text;return;}
  clearTimeout(timer);
  $("toast").textContent=text;
  $("toast").classList.add("visible");
  timer=setTimeout(()=>$("toast").classList.remove("visible"),1750);
}

export function raceHud(state,test,options,angle){
  $("back-edit").hidden=!test;
  $("time").textContent=clock(state.seconds);
  $("flags").lastElementChild.textContent=state.passed+"/"+state.flags;
  $("ribbons").lastElementChild.textContent=state.collected+"/"+state.ribbons;
  const prompt=$("onboard");
  prompt.hidden=state.seconds>.01;
  if(!prompt.hidden)prompt.innerHTML=options.touch?
    "Move with the stick. Hold ↑ to jump and glide.":
    "<span><kbd>WASD</kbd> Move</span><span><kbd>Space</kbd> Jump · hold to glide</span><span>Drag to look</span>";
  const direction=Math.atan2(state.marker[0]-state.feet[0],state.feet[2]-state.marker[2])-angle;
  $("route").firstElementChild.style.transform="rotate("+(direction-Math.PI*.5)+"rad)";
  $("route").lastElementChild.textContent=state.passed===state.flags?"Finish":"Flag "+(state.passed+1);
  $("route").hidden=state.complete||state.event>=3||$("toast").classList.contains("visible");
  $("air").hidden=state.ground>=0||state.complete;
  $("air").querySelector("progress").value=state.wind;
  $("flash").style.opacity=state.flash*1.1;
  if(messages[state.event])toast(messages[state.event]);
}

export function modal(page,context){
  const {state,name,index,test,options,worlds,result,removed}=context;
  const dismiss=button("close","Resume","primary","play");
  const select=(id,label,list,value) => '<label>'+label+'<select id="'+id+'" name="'+id+'">'+
    list.map((item,i)=>'<option value="'+i+'" '+(i===value?"selected":"")+'>'+esc(item)+'</option>').join("")+
    '</select></label>';
  const check=(id,label)=>'<label class="line">'+label+'<input type="checkbox" id="'+id+'" '+(options[id]?"checked":"")+'></label>';
  const text=value=>'<label>World name<input type="text" maxlength="28" required name="name" value="'+esc(value)+'"></label>';
  const title={
    settings:"Settings",outfit:"Pilot colors",pause:"Taking a breather",finish:"Course complete!",
    help:state.mode===2?"Build your course":"How to fly",create:"Build a world",library:"My worlds",
    file:"World options",rename:"Name this world",remove:"Delete this world?",unsaved:"Save a copy first"
  }[page];
  let body;
  if(page==="pause") {
    body='<div class="line"><h3>'+esc(name)+'</h3><span>'+clock(state.seconds)+'</span></div>'+dismiss+
      '<div class="columns">'+button("reset","Checkpoint","outline","restart")+button("restart","Restart","outline","play")+
      button("help","How to fly","outline","help")+button("settings","Settings","outline","settings")+'</div>'+
      (test?button("back-edit","Return to editor","navy","brush"):button("home","Course gallery","bare","home"));
  }else if(page==="finish"){
    body='<div class="score"><small>'+(test?"Playtest":result?.faster?"New personal best":"Finish time")+
      '</small><b>'+clock(state.seconds)+'</b></div><div class="line"><span>'+state.collected+'/'+state.ribbons+
      ' ribbons</span><span>'+state.passed+'/'+state.flags+' flags</span><span>'+plural(state.falls,"return")+'</span></div>'+
      (test?button("back-edit","Return to editor","primary","brush"):
        index>=0&&index<3?button("next","Next course","primary","arrow"):"")+
      button("restart","Race again","outline","restart")+button("home","Course gallery","bare","home")+
      (result?.saved===false?"<small>Your record could not be saved in this browser.</small>":"");
  }else if(page==="settings"){
    body=select("quality","Graphics",["Fast · no shadows","Balanced","Full","Auto · adapt to speed"],options.quality)+
      check("audio","Sound effects")+check("ghost","Race your fastest replay")+
      check("touch","Touch controls")+button("help","Controls","outline","help")+button("close","Done","primary","check");
  }else if(page==="outfit"){
    body=tones.map((label,i)=>'<button data-act="suit" data-v="'+i+'" class="livery '+
      (options.outfit===i?"active":"")+'"><b style="background:linear-gradient(125deg,'+pairs[i][0]+' 55%,'+pairs[i][1]+
      ' 56%)"></b>'+label+(options.outfit===i?icon("check"):"<span></span>")+'</button>').join("");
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
    body='<h3>'+esc(name)+'</h3><p>Changes save in this browser. Download a file to keep a backup or pass a course to a friend.</p>'+
      button("download","Download .kite","primary","download")+button("save","Save now","outline","save")+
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
      '<p>Scenery opens the balloon, koi and windmill kit. These decorations let racers pass through. Tap Platforms to return.</p>'+
      '<p>Add flags in the order racers should visit them. Use Earlier and Later to change the route. Test starts a practice flight.</p>'+
      '<p>Pan with Shift and drag or WASD. Orbit with right drag. Scroll to zoom. F frames the course. Q and E adjust height. Ctrl or ⌘ with Z undoes an edit.</p>':
      '<p>Reach the flags in order, then land under the checkerboard finish. Golden kite ribbons are optional.</p>'+
      '<p>Move with WASD, the arrow keys or the stick. Tap Space or ↑ to jump. Keep holding through the descent to glide. Land to refill your wings.</p>'+
      '<p>Drag the view or press Q and E to turn. Press R to return to your last flag, Shift and R to restart, and Escape to pause.</p>'+
      '<p>Springs and updrafts lift you. Arrows add speed. Leave the paper pads before they tear.</p>';
    body+=button("close","Got it","primary","check");
  }
  const dialog=$("dialog");
  dialog.querySelector("h2").textContent=title;
  $("content").innerHTML=body;
  $("warning").textContent="";
  if(!dialog.open)dialog.showModal();
  dialog.scrollTop=0;
}
