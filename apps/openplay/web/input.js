const $ = id => document.getElementById(id);
const clamp=(n,lo,hi)=>Math.max(lo,Math.min(hi,n));

export function controls(canvas,api,editor){
  const keys=new Set();
  const stick=$("joystick");
  let turn=null, steering=null, jumping=null, dx=0, dz=0;
  // Preserve a quick tap even if both events arrive between rendered frames.
  let pressedJump=false;
  let yaw=0, pitch=.415, radius=8.5;
  const race=()=>api.active()&&api.state().mode===1;
  function stop(){
    keys.clear();
    dx=dz=0;
    steering=jumping=turn=null;
    pressedJump=false;
    stick.firstElementChild.style.transform="";
    editor.cancel();
  }
  function reset(angle=0){
    stop();
    yaw=angle;
    pitch=.415;
    radius=8.5;
  }
  function face(state){
    const x=state.marker[0]-state.feet[0], z=state.feet[2]-state.marker[2];
    if(Math.hypot(x,z)>.05)yaw=Math.atan2(x,z);
    pitch=.415;
    turn=null;
  }
  addEventListener("keydown",e=>{
    if(!api.active()||e.target.matches("input,select,textarea"))return;
    const mode=api.state().mode;
    if(mode===0){
      if(e.code==="Enter"&&!e.target.matches("button"))api.action("play");
      return;
    }
    if(e.altKey)return;
    const ctrl=e.ctrlKey||e.metaKey;
    if(ctrl&&!["KeyZ","KeyY","KeyS"].includes(e.code))return;
    if(e.code==="Tab")return;
    e.preventDefault();
    if(e.repeat)return;
    if(!ctrl && !(mode===2 && e.code==="KeyD"&&e.shiftKey))keys.add(e.code);
    if(mode===1&&!ctrl&&e.code==="Space")pressedJump=true;
    if(mode===2){
      if(e.code==="KeyS"&&ctrl)api.action("save");
      else if(e.code==="Space")api.action("test");
      else if(e.code==="KeyH")api.action("help");
      else editor.key(e.code,ctrl,e.shiftKey);
    }else{
      if(e.code==="Escape"||e.code==="KeyP")api.action("pause");
      else if(e.code==="KeyF")api.action("face");
      else if(e.code==="KeyR")api.action(e.shiftKey?"restart":"reset");
      else if(e.code==="KeyH")api.action("help");
    }
  });
  addEventListener("keyup",e=>keys.delete(e.code));
  addEventListener("blur",()=>{
    stop();
    if(race()&&!api.state().complete)api.action("pause");
  });
  document.addEventListener("visibilitychange",()=>{
    if(document.hidden){
      stop();
      if(race()&&!api.state().complete)api.action("pause");
    }
  });
  canvas.addEventListener("contextmenu",e=>e.preventDefault());
  canvas.addEventListener("pointerdown",e=>{
    if(!race()||turn)return;
    turn={id:e.pointerId,x:e.clientX,y:e.clientY};
    canvas.setPointerCapture(e.pointerId);
  });
  canvas.addEventListener("pointermove",e=>{
    if(!race()||turn?.id!==e.pointerId)return;
    yaw+=(e.clientX-turn.x)*.006;
    pitch=clamp(pitch+(e.clientY-turn.y)*.005,.05,1.24);
    turn.x=e.clientX;turn.y=e.clientY;
  });
  canvas.addEventListener("wheel",e=>{
    if(!race())return;
    e.preventDefault();
    radius=clamp(radius*Math.exp(e.deltaY*.001),4.8,14);
  },{passive:false});
  function move(e){
    const rect=stick.getBoundingClientRect();
    const x=e.clientX-rect.x-rect.width/2;
    const y=e.clientY-rect.y-rect.height/2;
    const r=rect.width*.30;
    const mag=Math.max(r,Math.hypot(x,y));
    // Let a thumb near the vertical axis travel straight along narrow pads.
    dx=Math.abs(x)<r*.16&&Math.abs(y)>r*.65?0:x/mag;
    dz=-y/mag;
    stick.firstElementChild.style.transform="translate("+(dx*r)+"px,"+(-dz*r)+"px)";
  }
  stick.addEventListener("pointerdown",e=>{
    if(!race())return;
    steering=e.pointerId;
    stick.setPointerCapture(e.pointerId);
    move(e);
  });
  stick.addEventListener("pointermove",e=>{if(e.pointerId===steering)move(e);});
  $("jump").addEventListener("pointerdown",e=>{
    if(!race())return;
    jumping=e.pointerId;
    pressedJump=true;
    $("jump").setPointerCapture(e.pointerId);
  });
  function up(e){
    if(e.pointerId===jumping)jumping=null;
    if(e.pointerId===steering){
      steering=null;
      dx=dz=0;
      stick.firstElementChild.style.transform="";
    }
    if(e.pointerId===turn?.id)turn=null;
  }
  addEventListener("pointerup",up);addEventListener("pointercancel",up);
  function read(dt){
    const key=k=>Number(keys.has(k));
    if(api.state().mode===2){
      editor.pan(key("KeyD")-key("KeyA"),key("KeyS")-key("KeyW"),dt);
      return;
    }
    yaw+=(key("KeyE")-key("KeyQ"))*dt*2.30;
    const forward=key("KeyW")-key("KeyS")+key("ArrowUp")-key("ArrowDown")+dz;
    const side=key("KeyD")-key("KeyA")+key("ArrowRight")-key("ArrowLeft")+dx;
    const jump=pressedJump||keys.has("Space")||jumping!==null;
    pressedJump=false;
    return [dt,forward,side,Number(jump),yaw];
  }
  return {read,stop,reset,face,camera:()=>({yaw,pitch,radius})};
}
