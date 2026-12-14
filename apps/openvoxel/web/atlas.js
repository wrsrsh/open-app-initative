import { pinPoint } from "./engine.js";
import { icon } from "./icons.js";

// A saved place can be inside a structure. Reopen the same standing cell
// from the list, even if a later edit has placed a roof high above it.
export function inspectSite(engine, state, pins, requested, mode, detailed) {
  const here=engine.pinSite(-1,-1);
  const site=requested ?? pins.tracked?.site ?? (detailed ? here : -1);
  const point=site<0 ? null : pinPoint(site);
  const saved=pins.entries.find(pin=>pin.site===site);
  const active=!!saved && saved===pins.tracked;
  const route=point && engine.pinRoute(site);
  return {...pins, site, point, here, saved, active, route, mode, flying:state.flying};
}

const letter = n => String.fromCharCode(65+n);
const coord = v => v*3+1.5;
function badge(p) {
  const x=coord(p.x), z=coord(p.z);
  const cx=Math.max(16,Math.min(416,x));
  const cz=z+(z<39 ? 24 : -24);
  return {x,z,cx,cz};
}

export function pickSite(engine, canvas, event, chart) {
  const box=canvas.getBoundingClientRect();
  const cell=(v,left,width)=>Math.max(0,Math.min(143,Math.floor((v-left)*144/width)));
  const x=cell(event.clientX,box.left+canvas.clientLeft,canvas.clientWidth);
  const z=cell(event.clientY,box.top+canvas.clientTop,canvas.clientHeight);
  // Hit both the visible disk and its stem. Near an edge the disk moves
  // inwards so the letter and the touch target stay completely on the map.
  let nearest, reach=16;
  for(const pin of chart.entries) {
    const b=badge(pin);
    const disk=Math.hypot(b.cx-coord(x),b.cz-coord(z));
    const stem=Math.hypot(b.x-coord(x),b.z-coord(z))*1.6;
    const distance=Math.min(disk,stem);
    if(distance<reach){ nearest=pin; reach=distance; }
  }
  return nearest?.site ?? engine.pinSite(x,z);
}

function position(p) {
  return p.x+" E · "+p.z+" S · Floor "+(p.y-1);
}

export function pinPage(chart,escape) {
  const {point,saved,here,route,entries,active,mode,flying}=chart;
  const button=(action,title,symbol,style="ghost",disabled=false)=>
    '<button data-action="'+action+'" class="'+style+'" '+(disabled?"disabled":"")+'>'+
    icon(symbol)+title+'</button>';
  const nameForm=()=>'<form id="pin-form"><label>Place name<input type="text" name="place" maxlength="24" required '+
    'autocomplete="off" value="'+escape(saved?.name||"")+'" placeholder="e.g. Birch cove"></label>'+
    '<button class="gold" type="submit">'+icon("pin")+(saved?"Save name":"Save & track")+'</button></form>';
  const hint=!point?"Pick a place to mark":flying?"Land before following a trail.":
    !route?"No walking route. Use the compass or open a path.":
    route.length===1?"You are here":(route.length-1)+" steps by land or water";
  let details="";
  if(saved){
    if(mode==="remove") {
      details='<p>Remove this pin from your map and compass?</p><div class="columns">'+
        button("pin-cancel","Keep","close")+button("pin-delete","Remove","check","gold")+'</div>';
    }else if(mode==="rename") {
      details=nameForm()+button("pin-cancel","Cancel","close");
    }else{
      details=button("pin-walk","Follow trail","up","gold",!route||route.length===1)+
        button(active?"pin-hide":"pin-track",active?"Stop tracking":"Track on compass","pin")+
        '<div class="columns">'+button("pin-rename","Rename","edit")+button("pin-remove","Remove","close")+'</div>';
    }
  }else if(point){
    details=entries.length<8?nameForm():'<p>Remove a pin to make space for another.</p>';
  }
  const list=entries.map(pin=>
    '<button class="ghost" data-action="pin-select" data-value="'+pin.index+'" aria-pressed="'+(pin===saved)+'">'+
    '<span class="pin-number '+(pin===chart.tracked?"tracked":"")+'">'+letter(pin.index)+'</span>'+
    '<span><b>'+escape(pin.name)+'</b><small>'+position(pin)+'</small></span></button>').join("");
  return '<div class="columns pin-board"><div class="map-side">'+
    '<canvas id="map" width="432" height="432" tabindex="0" aria-label="Pick a place on the map. Arrow keys move one block."></canvas>'+
    '<small>Tap the map or mark your spot.</small></div>'+
    '<div class="pin-tools"><div class="spread"><h3>'+(saved?escape(saved.name):"New pin")+'</h3>'+
    button("pin-here","Here","pin","ghost",here<0)+'</div>'+
    '<div>'+(point?'<strong>'+position(point)+'</strong>':"")+'<small>'+hint+'</small></div>'+
    details+'</div></div>'+
    '<div class="spread"><strong>Saved pins · '+entries.length+'/8</strong>'+button("map","Travel map","map")+'</div>'+
    (list?'<div class="pin-list">'+list+'</div>':"");
}

export function drawPins(ctx,chart) {
  const x=p=>3*p.x+1.5, z=p=>3*p.z+1.5;
  ctx.save();
  if(chart.route?.length>1) {
    ctx.lineJoin="round";
    ctx.beginPath();
    ctx.moveTo(x(chart.route[0]),z(chart.route[0]));
    for(const p of chart.route.slice(1))ctx.lineTo(x(p),z(p));
    ctx.strokeStyle="#14333c"; ctx.lineWidth=9; ctx.stroke();
    ctx.strokeStyle="#92ffed"; ctx.lineWidth=5; ctx.stroke();
  }
  const pin=(p,label,active,selected)=>{
    const {x:a,z:b,cx,cz}=badge(p);
    const ink=selected?"#ffda82":active?"#92ffed":"#fffbeb";
    ctx.beginPath();
    ctx.moveTo(a,b);
    ctx.lineTo(cx-12,cz); ctx.lineTo(cx+12,cz);
    ctx.closePath();
    ctx.fillStyle=ink; ctx.fill();
    ctx.beginPath();
    ctx.arc(cx,cz,14,0,Math.PI*2);
    ctx.fillStyle=ink; ctx.fill();
    ctx.strokeStyle="#17322a"; ctx.lineWidth=3; ctx.stroke();
    ctx.fillStyle="#102822";ctx.font="bold 18px system-ui";
    ctx.fillText(label,cx,cz+6);
  };
  for(const p of chart.entries)if(p!==chart.saved)pin(p,letter(p.index),p===chart.tracked,false);
  if(chart.point)pin(chart.point,chart.saved ? letter(chart.saved.index) : "+",chart.active,true);
  ctx.restore();
}
