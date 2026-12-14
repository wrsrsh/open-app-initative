export const kinds = ["Deck","Spring","Shuttle","Flag","Paper","Updraft","Boost","Start","Finish","Balloon","Koi","Windmill","Hoop","Tide lift","Bell","Bridge"];
export const ink = ["#10c9c6","#ff794d","#ffce42","#7d72f0","#ff577f","#48dc93","#82b8fb","#f8f5eb"];
export const paints = ["Seafoam", "Papaya", "Mango", "Iris", "Berry", "Clover", "Sky", "Linen"];
export const themes = ["Lagoon","Peach peaks","Citrus","Moonrise"];
export const trails = [
  "Sunfish Pier","Paper Peaks","Mango Drift","Lantern Loop",
  "Pinwheel Bay","Tangerine Run","Koi Narrows","Comet Relay"
];
export const tours = ["Sky trails","Wind Tour"];
// Course slots 4–6 belong to the builder templates and the school.
export const courseId = index => index < 4 ? index : index + 3;
export const errors = ["","Outside the build area","Leave space between pieces",
  "Keep one start and one finish","This yard has room for 180 pieces",
  "Select a piece first","No more changes in this direction","Use a name with 1–28 characters",
  "Invalid platform or course","Damaged or unrecognized .kite file",
  "Choose one of your own parts. The original course is fixed.",
  "Use only the parts left in your kit.","Choose a part from this repair kit."];
export const edits = {undo:0,redo:1,delete:2,duplicate:3,rotate:4,earlier:5,later:6,theme:7};
export async function createEngine(){
  const response = await fetch("./kiteyard.wasm");
  if (!response.ok) throw Error("The course engine is missing. Build Kiteyard and reload.");
  const {instance} = await WebAssembly.instantiate(await response.arrayBuffer());
  const w = instance.exports;
  const bytes = (pointer,length) => new Uint8Array(w.memory.buffer,pointer,length);
  function send(data, apply){
    const pointer = w.reserve(data.length);
    if (!pointer) return 9;
    bytes(pointer,data.length).set(data);
    return apply();
  }
  function receive(length){
    return bytes(w.transfer(),length).slice();
  }
  return {
    open: w.open_course, mode: w.mode, advance:w.advance, recover:w.recover,
    appearance:w.appearance, refresh:w.refresh, select:w.select,
    tryLine:()=>!!w.try_line(),
    chart(from,to,method,animate,bells=false){
      const ptr=w.chart(from,to,method,Number(animate),Number(bells));
      if(!ptr)return null;
      const a=new Float32Array(w.memory.buffer,ptr,18);
      return {line:a[0],arrived:!!a[1],seconds:a[2],closest:a[3],touched:a[4],jumpAt:a[5],
        yaw:a[6],lift:!!a[7],low:Array.from(a.slice(8,11)),high:Array.from(a.slice(11,14)),
        takeoff:Array.from(a.slice(14,17)),active:a[17]};
    },
    meet:(op,count=0,rule=0)=>!!w.meet(op,count,rule),
    meetBoard(){
      const pointer=w.meet_board();
      if(!pointer)return null;
      const rows=new Uint32Array(w.memory.buffer,pointer,32);
      const pilots=Array.from({length:rows[0]},(_,id)=>{
        const i=8+id*6;
        return {id,state:rows[i],ticks:rows[i+1],misses:rows[i+2],
          falls:rows[i+3],total:rows[i+4],wins:rows[i+5]};
      });
      return {pilots,rule:rows[1],round:rows[2],pilot:rows[3]-1,leader:rows[4]-1,
        ribbons:rows[5],flying:!!rows[6],penalty:rows[7]};
    },
    split(){
      const ticks=w.meet_split();
      return ticks===-2147483648 ? null : ticks;
    },
    repair:(id,data)=>data?send(data,()=>w.repair(id,1)):w.repair(id,0),
    repairStatus(brush=-1){
      const pointer=w.repair_status(brush);
      if(!pointer)return null;
      const [id,fixed,installed,budget,used,certified,remaining,kinds,kind,x,h,z,width,d,ink,turn,ribbon]=
        new Int16Array(w.memory.buffer,pointer,17);
      return {id,fixed,installed,budget,used,certified:!!certified,remaining,kinds,
        suggestion:kind<0?null:{kind,x,h,z,w:width,d,ink,turn,ribbon:!!ribbon}};
    },
    swatch:i=>[0,1].map(part=>"#"+w.swatch(i,part).toString(16).padStart(6,"0")),
    clearPreview:w.clear_preview, pick:(origin,dir)=>w.pick(...origin,...dir),
    edit:(name,value=0)=>Object.hasOwn(edits,name)?w.edit(edits[name],value):8,
    name:()=>new TextDecoder().decode(bytes(w.name_ptr(),w.name_len())),
    rename:name=>send(new TextEncoder().encode(name),w.rename),
    save:()=>receive(w.save()), load:data=>send(data,w.load),
    trace:()=>receive(w.trace()), ghost:data=>send(data,w.ghost),
    pad(p,{replace=false,preview=false}={}){
      const action = (preview?0:2) + Number(replace);
      return w.pad(action,p.kind,p.x,p.h,p.z,p.w,p.d,p.ink,p.turn,Number(p.ribbon));
    },
    state(){
      const ptr = w.snapshot();
      const a = new Float32Array(w.memory.buffer,ptr,45).slice();
      return {
        mode:a[0],revision:a[1],theme:a[2],length:a[3],flags:a[4],ribbons:a[5],
        selected:a[6],undo:a[7],redo:a[8],isolated:a[9],seconds:a[10],complete:!!a[11],
        passed:a[12],collected:a[13],falls:a[14],feet:a.slice(15,18),velocity:a.slice(18,21),
        facing:a[21],ground:a[22],wind:a[23],gliding:!!a[24],boost:a[25],flash:a[26],
        event:a[27],next:a[28],marker:a.slice(29,32),safe:a[32],celebration:a[33],outfit:a[34],ticks:a[35],
        lift:a[36]<0?null:{level:a[36],rising:!!a[37]},
        bells:a[38],bridges:a[39],active:a[40],lastBell:a[41],
        edgeYaw:a[42]?a[43]:null,recovery:a[44]
      };
    },
    plan(length) {
      const pointer=w.plan();
      const raw=new Int16Array(w.memory.buffer,pointer,length*10);
      return Array.from({length},(_,i)=>{
        const [kind,x,h,z,w,d,ink,turn,ribbon,order] = raw.subarray(i*10,i*10+10);
        return {kind,x,h,z,w,d,ink,turn,ribbon:!!ribbon,order};
      });
    },
    meshes(time,submit){
      const base = w.background();
      if (base) submit(0,bytes(base,w.vertices(0)*20));
      const live = w.foreground(time);
      submit(1,bytes(live,w.vertices(1)*20),w.overlay());
    },
    counters:()=>({ wasmBytes:w.memory.buffer.byteLength, staticTriangles:w.vertices(0)/3, movingTriangles:w.vertices(1)/3 })
  };
}
