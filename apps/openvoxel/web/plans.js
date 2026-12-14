import { colors, names } from "./engine.js";
import { icon } from "./icons.js";

const $ = id => document.getElementById(id);
const descriptions = [
  ["Lantern arch", "Adds a travel stop to your map."],
  ["Boardwalk", "A lit crossing over water or a gap."],
  ["Stairway", "Walk up four levels without jumping."],
  ["Hillside cabin", "A pitched roof and a lantern arch."],
  ["Observatory", "A skylight for the northern lights."],
  ["Garden bed", "Plant flowers and harvest building materials."]
];
const warnings = [
  "", "Stay inside the valley", "Blocked · move or turn the plan",
  "Move the plan away from you", "Build within ten blocks",
  "Missing materials", "Restore more towers", "Add a block on layer 1"
];

// The illustrations use the same cells that Rust will place in the world.
export function miniature(parts) {
  const pieces = [];
  let lowX=Infinity,lowY=Infinity,highX=-Infinity,highY=-Infinity;
  for (let i=0; i<parts.length; i+=4) {
    const [x,y,z,b]=parts.subarray(i,i+4);
    const u=(x-z)*13,v=(x+z)*6-y*15;
    lowX=Math.min(lowX,u-14);
    lowY=Math.min(lowY,v-16);
    highX=Math.max(highX,u+14);
    highY=Math.max(highY,v+13);
    pieces.push({u,v,b,order:x+y+z});
  }
  pieces.sort((a,b)=>a.order-b.order);
  const blocks = pieces.map(({u,v,b}) =>
    '<g transform="translate('+u+' '+v+')"><path fill="'+colors[b]+'" d="M0-15 13-9V6L0 12-13 6V-9Z"/>'+
    '<path fill="#fff" opacity=".26" d="M0-15 13-9 0-3-13-9Z"/>'+
    '<path fill="#162326" opacity=".24" d="M0-3 13-9V6L0 12Z"/></g>'
  ).join("");
  return '<svg viewBox="'+[lowX,lowY,highX-lowX,highY-lowY].join(" ")+'" aria-hidden="true">'+blocks+'</svg>';
}

export function patterns(engine) {
  return engine.catalogue().map(spec => ({
    ...spec, illustration:miniature(spec.parts),
    name:descriptions[spec.id][0], hint:descriptions[spec.id][1]
  }));
}

function bill(spec,state) {
  return spec.cost.map(([b,n])=>{
    const lack=!state.creative && state.items[b]<n;
    return '<span class="'+(lack?"lacking":"")+'">'+names[b]+" "+(lack?state.items[b]+"/":"")+n+"</span>";
  }).join(" · ");
}

export function planCards(catalogue,state) {
  const lit=state.sites.filter((_,i)=>state.signals & (1<<i)).length;
  const cards=catalogue.map(spec=>{
    const locked=!state.creative && spec.towers>lit;
    const label=locked?"Light "+spec.towers+(spec.towers===1?" tower":" towers"):spec.hint;
    return '<button class="row pattern" data-action="design" data-value="'+spec.id+'" '+(locked?"disabled":"")+'>'+
      '<span class="sample">'+spec.illustration+'</span><span class="copy"><b>'+spec.name+'</b>'+
      '<small>'+label+'</small><small class="bill">'+bill(spec,state)+'</small></span>'+
      icon(locked?"locked":"arrow")+'</button>';
  });
  return '<p>Choose a plan to preview it nearby. Materials are spent when you build.</p>'+
    '<div class="plan-choices">'+
      '<button class="ghost" data-action="bench">'+icon("bench")+'Drafting bench</button>'+
      '<button class="ghost" data-action="garden">'+icon("garden")+'Weather garden</button>'+
    '</div>'+
    '<div class="stack">'+cards.join("")+'</div>';
}

const move = {up:[0,-1],down:[0,1],left:[-1,0],right:[1,0]};
const keys = {
  ArrowUp:"up",ArrowDown:"down",ArrowLeft:"left",ArrowRight:"right",
  KeyW:"up",KeyS:"down",KeyA:"left",KeyD:"right",
  KeyR:"turn",KeyQ:"previous",KeyE:"next",Escape:"close",Enter:"confirm",Backspace:"undo"
};

function centerOf(cells) {
  const lo=[Infinity,Infinity,Infinity], hi=[-Infinity,-Infinity,-Infinity];
  for (let i=0;i<cells.length;i+=4) {
    for (let j=0;j<3;j++) {
      lo[j]=Math.min(lo[j],cells[i+j]);
      hi[j]=Math.max(hi[j],cells[i+j]+1);
    }
  }
  return {focus:lo.map((v,i)=>(v+hi[i])*.5), size:lo.map((v,i)=>hi[i]-v)};
}

// Hold the chosen bearing. When a tree or ridge hides the site, try
// progressively higher viewpoints. Sample the pre-build survey so the
// completed roof never pushes the camera away from its own doorway.
export function planView(cells,survey,angle,pitch,aspect) {
  const {focus:[x,y,z],size:[w,h,d]}=centerOf(cells);
  const radius=Math.max(8,h*1.8+Math.hypot(w,d)*.54,Math.hypot(w,d)*1.28/aspect);
  const offset=aspect<1?.085:.035;
  const count=Math.ceil(radius*4);
  const clear=(eye,sx,sy,sz)=>{
    for(let i=1;i<=count;i++){
      const t=i/count;
      const ax=sx+(eye[0]-sx)*t,az=sz+(eye[2]-sz)*t;
      if(ax<0||ax>=144||az<0||az>=144)continue;
      if(Math.abs(ax-x)<w/2 && Math.abs(az-z)<d/2)continue;
      const height=survey[(Math.floor(az)*144+Math.floor(ax))*2+1]+1;
      if(sy+(eye[1]-sy)*t<height+.1)return 0;
    }
    return 1;
  };
  let best=-1,view;
  for(let a=pitch;;a=Math.max(-1.29,a-.055)){
    const horizontal=radius*Math.cos(a);
    const eye=[x-horizontal*Math.sin(angle),y-radius*Math.sin(a),z+horizontal*Math.cos(angle)];
    let score=6*clear(eye,x,y,z);
    for(const i of [-.39,.39]){
      for(const j of [-.39,.39])score+=clear(eye,x+w*i,y-h*.24,z+d*j);
    }
    if(score>best){
      view={eye,yaw:angle,pitch:a-offset};
      best=score;
    }
    if(best===10 || a<=-1.29)return view;
  }
}

export function createPlanner(canvas,engine,catalogue,sounds,invalidate,exit) {
  const panel=$("planner"), build=$("construct");
  let spec, proposal, placed, angle, pitch, state, time, drag, survey;
  let builtMessage;
  function landmarks() {
    return {havens:new Set(engine.havens().map(h=>h.key)),beds:engine.garden().total};
  }
  function describe(before) {
    const now=landmarks();
    const gate=[...now.havens].some(key=>!before.havens.has(key));
    const bed=now.beds>before.beds;
    if(gate && bed)return "Built · haven and garden";
    if(gate)return "Built · haven on the map";
    if(bed)return "Built · garden bed";
    return "Built";
  }
  function details() {
    const status=proposal.status;
    panel.classList.toggle("placed",placed);
    panel.classList.toggle("blocked",!placed && status!==0);
    $("site-name").textContent=spec.name;
    $("site-address").textContent=proposal.x+" E · "+proposal.z+" S · "+spec.count+(spec.count===1?" block":" blocks");
    $("site-bill").innerHTML=placed?"":bill(spec,state);
    $("site-status").textContent=placed ? builtMessage : warnings[status] || "Ready to build";
    build.disabled=!placed && status!==0;
    build.innerHTML=icon(placed?"check":"plans")+(placed?"Keep":"Build");
    $("cancel-build").setAttribute("aria-label",placed?"Keep and resume":spec.id===catalogue.length?"Back to drawing":"Back to plans");
    invalidate();
  }
  function open(id,current,clock,drawing=null) {
    state=current;
    time=clock;
    placed=false;
    spec=drawing || catalogue[id];
    proposal=engine.proposal(id);
    survey=engine.survey();
    angle=proposal.turn*Math.PI/2-.49;
    pitch=-.58;
    document.body.dataset.screen="planner";
    details();
    canvas.focus();
  }
  function step(dx,dz) {
    const {id,x,z,turn}=proposal;
    const a=Math.round(angle/(Math.PI/2))*Math.PI/2;
    const right=Math.round(dx*Math.cos(a)-dz*Math.sin(a));
    const back=Math.round(dx*Math.sin(a)+dz*Math.cos(a));
    const bound=v=>Math.max(0,Math.min(143,v));
    proposal=engine.proposal(id,bound(x+right),bound(z+back),turn);
  }
  function action(cmd) {
    if (!spec) return;
    const {id,x,z,turn}=proposal;
    if (cmd==="close" || cmd==="confirm" && placed) {
      if (placed) engine.review(false);
      drag=spec=null;
      document.body.dataset.screen="play";
      return exit(placed,proposal);
    }
    if (cmd==="previous" || cmd==="next") {
      angle+=cmd==="previous"?-Math.PI/2:Math.PI/2;
    } else if (cmd==="undo" && placed) {
      if (!engine.review(true)) return;
      state=engine.state();
      placed=false;
      proposal=engine.proposal(id,x,z,turn);
    } else if (!placed) {
      if (cmd==="confirm" && !proposal.status) {
        const before=landmarks();
        const issue=engine.construct(proposal);
        if (issue) proposal=engine.proposal(id,x,z,turn);
        else {
          placed=true;
          builtMessage=describe(before);
          state=engine.state();
          sounds.cue(2,9);
        }
      } else if (cmd==="turn") proposal=engine.proposal(id,x,z,(turn+1)%4);
      else if (cmd==="center") proposal=engine.proposal(id);
      else if (move[cmd]) step(...move[cmd]);
    }
    details();
  }

  panel.addEventListener("click", event=>{
    const button=event.target.closest("[data-plan]");
    if (!button) return;
    action(button.dataset.plan);
    if (spec && event.detail) canvas.focus();
  });
  addEventListener("keydown", event=>{
    if (!spec || event.metaKey || event.altKey || event.ctrlKey) return;
    const command=keys[event.code];
    if (!command || (event.code==="Enter" && event.target.closest("button"))) return;
    event.preventDefault();
    if (!event.repeat || move[command]) action(command);
  });
  canvas.addEventListener("pointerdown", event=>{
    if (!spec || drag || event.button!==0) return;
    canvas.setPointerCapture(event.pointerId);
    drag=event;
  });
  canvas.addEventListener("pointermove", event=>{
    if (!spec || event.pointerId!==drag?.pointerId) return;
    angle+=(event.clientX-drag.clientX)*.008;
    pitch=Math.max(-1.29,Math.min(-.21,pitch+(event.clientY-drag.clientY)*.006));
    drag=event;
    invalidate();
  });
  canvas.addEventListener("lostpointercapture", ()=>{drag=null;});
  function draw(render,quality) {
    const view=planView(proposal.cells,survey,angle,pitch,canvas.width/canvas.height);
    render({...state,...view,underwater:false},time,{
      quality,hideAim:true,plan:placed?null:proposal,fov:58
    });
  }
  return {open,draw,action};
}
