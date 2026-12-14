// Worlds stay editable on this origin. Records key off a course's checksum
// so changing a jump cannot silently preserve an old time or replay.
const prefix = "kiteyard.v1.";
const read = key => {
  try { return JSON.parse(localStorage.getItem(prefix+key)); }
  catch { return null; }
};
export const write = (key,value) => {
  try { localStorage.setItem(prefix+key,JSON.stringify(value)); return true; }
  catch { return false; }
};
export function preferences(){
  const obj=read("preferences")||{};
  return {
    outfit:Number.isInteger(obj.outfit)?obj.outfit:0,
    quality:[0,1,2,3].includes(obj.quality)?obj.quality:3,
    audio:obj.audio!==false,
    ghost:obj.ghost!==false,
    contrast:obj.contrast===true,
    tapGlide:obj.tapGlide===true,
    edgeStops:obj.edgeStops===true,
    touch:typeof obj.touch==="boolean"?obj.touch:matchMedia("(pointer: coarse)").matches
  };
}
const pack = bytes => {
  let raw="";
  for(let i=0;i<bytes.length;i+=8192)raw+=String.fromCharCode(...bytes.subarray(i,i+8192));
  return btoa(raw);
};
export function unpack(raw){
  try {return Uint8Array.from(atob(raw),s=>s.charCodeAt(0));}
  catch{return new Uint8Array();}
}
export const signature = engine => {
  const bytes=engine.save();
  return [...bytes.subarray(bytes.length-4)].map(b=>b.toString(16).padStart(2,"0")).join("");
};
export const graduated = () => read("school")===true;
// Repair Club drafts and badges stay separate from custom worlds and times.
export const repaired = id => read("badge."+id)===true;
export function draft(id){
  let raw;
  try {raw=localStorage.getItem(prefix+"repair."+id);}
  catch {return null;}
  if(raw===null)return null;
  // Opening a job automatically saves it. Treat a malformed draft differently
  // from an empty slot so it cannot silently overwrite the existing bytes.
  try {
    const item=JSON.parse(raw);
    if(typeof item?.data==="string" && item.data.length<=5464)return item;
  }catch{}
  return {damaged:true};
}
export const saveDraft = (job,engine) => write("repair."+job.id,{
  installed:job.installed, data:pack(engine.save())
});
export function record(key){
  const obj=read("best."+key);
  if(!Number.isFinite(obj?.seconds)||obj.seconds<=0)return null;
  return obj;
}
export function complete(key,state,engine){
  const best=record(key);
  const faster=!best||best.seconds>state.seconds;
  const data={
    seconds:faster?state.seconds:best.seconds,
    bestRibbons:Math.max(best?.bestRibbons||0,state.collected),
    // These two goals must be met in one flight, even if it was slower.
    clean:best?.clean===true || (state.falls===0 && state.collected===state.ribbons),
    path:faster?pack(engine.trace()):best.path,
    fewestFalls:Math.min(best?.fewestFalls??Infinity,state.falls)
  };
  return {faster,saved:write("best."+key,data),data};
}
export function library(){
  const list=read("worlds");
  return Array.isArray(list)?list.filter(item=>
    typeof item?.data==="string"&&typeof item?.name==="string"&&Number.isInteger(item?.id)
  ):[];
}
export function saveWorld(list,id,engine,state){
  const prior=list.findIndex(item=>item.id===id);
  if(prior!==-1)list.splice(prior,1);
  list.unshift({id,name:engine.name(),data:pack(engine.save()),length:state.length,flags:state.flags,theme:state.theme});
  return write("worlds",list);
}
export function deleteWorld(list,id){
  const keep=list.filter(item=>item.id!==id);
  if(!write("worlds",keep))return false;
  list.splice(0,list.length,...keep);
  return true;
}
export function download(engine){
  const link=document.createElement("a");
  link.href=URL.createObjectURL(new Blob([engine.save()],{type:"application/octet-stream"}));
  link.download=(engine.name().replace(/[^\p{L}\p{N}\s-]/gu,"").trim()||"Course")+".kite";
  link.click();
  setTimeout(()=>URL.revokeObjectURL(link.href),5000);
}
