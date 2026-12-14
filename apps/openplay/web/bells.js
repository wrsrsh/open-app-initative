// Rust owns the links. The editor and flight read the same channel numbers.
import { ink } from "./engine.js";
import { icon, plural } from "./art.js";

export const bell=14;
export const bridge=15;
export const paired=p=>p?.kind===bell||p?.kind===bridge;

function first(mask) {
  return ink.findIndex((_,i)=>(mask & (1<<i))!==0);
}

export function channelFor(kind,p,state,preferred) {
  if(kind!==bell && kind!==bridge)return preferred;
  if(paired(p))return p.ink;
  const missing=kind===bell?state.bridges & ~state.bells:state.bells & ~state.bridges;
  const found=first(missing);
  return found<0?preferred:found;
}

export function warning(state) {
  const id=first(state.bridges & ~state.bells);
  return id<0?"":"Bridge "+(id+1)+" needs Bell "+(id+1)+".";
}

export function describe(p,pads) {
  const key=p.ink+1;
  const trigger=p.kind===bell;
  const matches=pads.filter(other=>other.kind===(trigger?bridge:bell) && other.ink===p.ink);
  if(!matches.length)return trigger?
    "Place a Bridge with number "+key+" to make a link.":
    "Needs Bell "+key+". Match numbers using the paint below.";
  if(trigger)return "Land here to open "+plural(matches.length,"bridge")+" marked "+key+".";
  return "Ring Bell "+key+" to open this deck for the whole flight.";
}

export function channels(state) {
  const bar=document.getElementById("channels");
  const mask=state.bridges;
  if(!mask||state.complete){
    if(!bar.hidden)bar.hidden=true;
    return;
  }
  const code=mask|(state.active<<8)|(state.bells<<16);
  if(!bar.hidden&&bar.dataset.code===String(code))return;
  bar.hidden=false;
  bar.dataset.code=code;
  bar.innerHTML=icon("bell")+ink.map((color,i)=>{
    if(!(mask&(1<<i)))return "";
    const lit=(state.active&(1<<i))!==0;
    const status=lit?"open":state.bells&(1<<i)?"closed":"missing bell";
    const label="Bridge "+(i+1)+" · "+status;
    return '<b style="--paint:'+color+'" data-channel="'+(i+1)+'" data-lit="'+lit+
      '" title="'+label+'" aria-label="'+label+'">'+(i+1)+'</b>';
  }).join("");
}
