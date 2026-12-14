// Bindings for the Rust session. Copy short-lived views before Wasm can grow memory.
export const names = [
  "Air", "Sod", "Loam", "Shale", "Fir", "Fir boughs", "Sand", "Planks", "Skyglass",
  "Lantern", "Amber", "Clay tiles", "Snow", "Maple", "Chalk", "Basalt",
  "Foundation", "Old stone", "Lens cradle", "Signal", "Water", "Sun lens"
];

export const colors = [
  "#ffffff", "#9eaf57", "#a46e51", "#899198", "#97614b", "#38836b", "#e8c78e",
  "#cb8c59", "#a2e6de", "#ffbc50", "#ff9a37", "#c35837", "#e8f3ff", "#dc702a",
  "#d2c6a8", "#505267", "#535266", "#c1ac8b", "#6b6576", "#ffe375", "#368c9d",
  "#ffdb61"
];

export const sites = ["The West Arch", "Ridgeway", "High Bell"];
export const recipes = [
  [21, 1, [[10, 2], [6, 2]]], [7, 6, [[4, 1]]], [9, 3, [[10, 1], [3, 1]]],
  [8, 4, [[6, 2], [10, 1]]], [11, 6, [[2, 2], [3, 1]]]
];

// Index a standing cell with the same (z, x, y) layout as the Rust terrain.
export function pinPoint(site) {
  const column = Math.floor(site/56);
  return {site, x:column%144, y:site%56, z:Math.floor(column/144)};
}

export async function createEngine() {
  const reply = await fetch("./duskvale.wasm");
  if (!reply.ok) throw new Error("Duskvale needs its compiled world engine.");
  const { instance } = await WebAssembly.instantiate(await reply.arrayBuffer());
  const wasm = instance.exports;
  wasm.start(7031, 0);
  const bytes = (ptr, length) => new Uint8Array(wasm.memory.buffer, ptr, length);
  function pass(data) {
    const ptr = wasm.buffer(data.length);
    if (!ptr || !data.length) return false;
    bytes(ptr, data.length).set(data);
    return true;
  }
  return {
    memoryBytes: () => wasm.memory.buffer.byteLength,
    start: wasm.start,
    command: wasm.command,
    wake: index => !!wasm.wake(index),
    forecast() {
      const ptr = wasm.forecast();
      const a = new Float32Array(wasm.memory.buffer, ptr, 25);
      return Array.from({length:5}, (_,id) => {
        const i = id*5;
        return {id, day:a[i], hour:a[i+1], rain:a[i+2], clouds:a[i+3], snowline:a[i+4]};
      });
    },
    animals() {
      const ptr=wasm.animals();
      const data=new Float32Array(wasm.memory.buffer,ptr);
      return data.subarray(1,1+data[0]*16);
    },
    wildlife() {
      const ptr=wasm.wildlife();
      const data=new Float32Array(wasm.memory.buffer,ptr,24);
      return Array.from({length:4},(_,id)=>{
        const i=id*6;
        return {id,center:data[i]<0 ? null : [...data.subarray(i,i+3)],
          day:data[i+3],minute:data[i+4],sky:data[i+5]};
      });
    },
    watchAnimal:(id,revisit=false)=>!!wasm.watch_animal(id,Number(revisit)),
    sighting:wasm.sighting,
    garden() {
      const ptr=wasm.garden();
      const rows=new Float32Array(wasm.memory.buffer,ptr);
      const beds=Array.from({length:rows[0]},(_,id)=>{
        const i=5+id*8;
        return {...pinPoint(rows[i]),near:!!rows[i+1],open:!!rows[i+2],clear:!!rows[i+3],
          kind:rows[i+4],stage:rows[i+5],item:rows[i+6],amount:rows[i+7]};
      });
      return {beds,picked:rows[1],limit:rows[2],planted:rows[3],total:rows[4]};
    },
    tend: wasm.tend,
    gardenRoute: site=>!!wasm.garden_route(site),
    pinSite: wasm.pin_site,
    pinRoute(site, walk=false) {
      const ptr = wasm.pin_route(site,Number(walk));
      if (!ptr) return null;
      const cells = new Float32Array(wasm.memory.buffer,ptr);
      return Array.from(cells.subarray(1,1+cells[0]),pinPoint);
    },
    pins() {
      const length=wasm.pins();
      const data=bytes(wasm.buffer(0),length);
      const decoder=new TextDecoder();
      let i=2;
      const entries=Array.from({length:data[0]},(_,index)=>{
        const x=data[i++], y=data[i++], z=data[i++], size=data[i++];
        const name=decoder.decode(data.subarray(i,i+size));
        i+=size;
        return {name,x,y,z,index,site:(z*144+x)*56+y};
      });
      return {entries, tracked:entries[data[1]-1]};
    },
    editPin(action, id, name="") {
      const op=["add","rename","track","hide","remove"].indexOf(action);
      if (op<0) return false;
      if (op<2) {
        const text=new TextEncoder().encode(name.trim());
        if (!text.length || text.length>96) return false;
        const ptr=wasm.buffer(text.length);
        if (!ptr) return false;
        bytes(ptr,text.length).set(text);
      }
      return !!wasm.edit_pin(op,id);
    },
    tick: wasm.tick,
    sketch(source=-1,data=null) {
      if (source===-3 && (!data || data.length>512 || !pass(data))) return 1;
      return wasm.sketch_open(source);
    },
    sketchInfo(data=null) {
      if (data && (data.length>512 || !pass(data))) return null;
      const ptr=wasm.sketch_info(Number(!!data));
      if (!ptr) return null;
      const info=new Float32Array(wasm.memory.buffer,ptr);
      const [count,undo,redo,pivot,side,limit,n]=info;
      const cost=[];
      for(let i=0;i<names.length;i++){
        const q=info[7+i];
        if (q) cost.push([i,q]);
      }
      const start=7+names.length;
      const end=start+side**3;
      const grid=Uint8Array.from(info.subarray(start,end));
      const name=new TextDecoder().decode(Uint8Array.from(info.subarray(end,end+n)));
      return {name,count,undo,redo,pivot,side,limit,cost,grid};
    },
    sketchName(value) {
      if (!value || !pass(new TextEncoder().encode(value))) return 7;
      return wasm.sketch_edit(8,0,0,0,0);
    },
    sketchChange:wasm.sketch_edit,
    sketchFile() {
      const len=wasm.sketch_export();
      return bytes(wasm.buffer(0),len).slice();
    },
    catalogue() {
      const ptr = wasm.catalogue();
      const values = new Float32Array(wasm.memory.buffer, ptr);
      const result = [];
      let at = 1;
      for (let id=0; id<values[0]; id++) {
        const towers = values[at++], count = values[at++];
        const cost = [];
        for (let b=0; b<names.length; b++) {
          const n = values[at++];
          if (n) cost.push([b,n]);
        }
        result.push({ id,towers,count,cost,parts:values.slice(at,at + count*4) });
        at += count*4;
      }
      return result;
    },
    proposal(id, x=0, z=0, turn=-1) {
      const ptr = wasm.proposal(id,x,z,turn);
      if (!ptr) throw Error("Unknown building plan");
      const a = new Float32Array(wasm.memory.buffer,ptr);
      return {
        id, status:a[1], turn:a[2], x:a[3], y:a[4], z:a[5],
        cells:a.slice(6,6+a[0]*4)
      };
    },
    construct: p => wasm.construct(p.id,p.x,p.z,p.turn),
    review: undo => !!wasm.review(Number(undo)),
    havens() {
      const ptr = wasm.havens();
      const a = new Float32Array(wasm.memory.buffer,ptr);
      return Array.from({length:a[0]},(_,i)=>({
        key:a[1+i*4], x:a[2+i*4], y:a[3+i*4], z:a[4+i*4]
      }));
    },
    visitHaven: key => !!wasm.visit_haven(key),
    waypoint() {
      const ptr = wasm.waypoint();
      return ptr ? [...new Float32Array(wasm.memory.buffer, ptr, 3)] : null;
    },
    state() {
      const ptr = wasm.snapshot();
      const s = new Float32Array(wasm.memory.buffer, ptr, 129).slice();
      return {
        seed: wasm.seed() >>> 0,
        eye: s.subarray(0, 3), yaw: s[3], pitch: s[4], hour: s[5], day: s[6],
        creative: !!s[7], flying: !!s[8], selected: s[9], progress: s[10], near: s[11],
        focus: s.subarray(12, 15), target: s[15], signals: s[16],
        mined: s[17], built: s[18], revision: s[19], event: s[20], material: s[21],
        changed: s.subarray(22, 25), underwater: !!s[25], grounded: !!s[26],
        swimming: !!s[27], items: s.subarray(28, 50),
        sites: [s.subarray(50, 53), s.subarray(53, 56), s.subarray(56, 59)],
        lights: s.subarray(60, 108), belt: [...s.subarray(108,115)], objective: s[115],
        atTrailEnd: !!s[116], speed: s.subarray(117,120), observed: s[120], cellAfterEdit: s[123],
        trailStep: s[121], trailLength: s[122], walk: s[128],
        rain: s[124], clouds: s[125], snowline: s[126], shelter: s[127]
      };
    },
    mesh(submit) {
      let id;
      let updated = 0;
      while ((id = wasm.next_chunk()) >= 0) {
        // Solid blocks, transparent surfaces and two-sided grass cutouts.
        for (let layer = 0; layer < 3; layer++) {
          submit(id, layer, bytes(wasm.faces(layer), wasm.count(layer) * 12));
        }
        updated++;
      }
      return updated;
    },
    survey() {
      return bytes(wasm.survey(), 144 * 144 * 2).slice();
    },
    save() {
      const len = wasm.save();
      return bytes(wasm.buffer(0), len).slice();
    },
    restore(data) {
      return pass(data) && !!wasm.restore();
    }
  };
}
