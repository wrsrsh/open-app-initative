import { ink, trails } from "./engine.js";

const paths = {
  bell:"M3 18h18l-2-3-1-6a6 6 0 0 0-12 0l-1 6ZM10 21q2 2 4 0M12 3V1",
  wave:"M3 11V5m-2 2 2-2 2 2m5 1 3-4 3 4m-3-4v6m6-1V3M2 14q3-3 5 0t5 0 5 0 5 0M2 20q3-3 5 0t5 0 5 0 5 0",
  arc:"M2 19h5m10 0h5M4 16Q11 -7 20 15m-5-2 5 2 1-5",
  group:"M12 8A4 4 0 1 1 4 8a4 4 0 1 1 8 0ZM1 20v-2q.5-4 7-4t7 4v2Zm14-16a4 4 0 0 1 0 8m2 2q5 0 5 5v1h-4",
  spanner: "m4 17 8-8a6 6 0 0 1 7-7l-4 4 3 3 4-4a6 6 0 0 1-7 7l-8 8q-3 3-5 0-1-1 2-3ZM6 17l.1.1",
  hoop: "M5 12a7 8.8 0 1 1 14 0 7 8.8 0 1 1-14 0M5 12 1 11l1 5m17-4 4-1-1 5m-10-8 3 4-3 4-3-4Z",
  book: "M3 4h6q3 0 3 2 0-2 3-2h6v15h-6q-3 0-3 2 0-2-3-2H3ZM12 6v15M6 9h3M6 13h3M15 9h3M15 13h3",
  lock: "M5 10h14v10H5ZM8 10V7a4 4 0 0 1 8 0v3M12 14v2",
  helmet: "M3 14V11a9 9 0 1 1 18 0v3M3 14q0-5 9-5t9 5q0 6-9 6t-9-6ZM9 13v2m6-2v2M12 2V0",
  folder: "M3 19V5h7l2 3h9v11ZM3 11h18",
  settings: "M10 3h4l1 2 2 1 3-1 2 4-2 2v2l2 2-2 4-3-1-2 1-1 2h-4l-1-2-2-1-3 1-2-4 2-2v-2L2 9l2-4 3 1 2-1Zm5 9a3 3 0 1 1-6 0 3 3 0 1 1 6 0",
  play: "M6 3v18l15-9Z",
  brush: "m7 14 10-11q1-1 3 1t1 3L10 17ZM10 17q-1 5-8 4 2-2 2-4t3-3",
  plus: "M5 12h14M12 5v14",minus:"M5 12h14",
  pause: "M8 5v14m8-14v14",
  restart: "M3 11a9 9 0 1 1 3 8M3 4v7h7",
  wing: "M3 20Q3 4 21 3l-2 6-6 1 4 2-3 3-5 1 2 2Z",
  arrow: "M4 12h16m-6-6 6 6-6 6",
  up: "M12 21V3M4 11l8-8 8 8",
  close: "M6 6l12 12M18 6 6 18",
  home: "m2 11 10-9 10 9m-17-2v11h14V9m-9 11v-7h4v7",
  undo: "M9 5 3 11l6 6M3 11h10q8 0 8 8",
  redo: "m15 5 6 6-6 6m6-6h-10q-8 0-8 8",
  sliders: "M3 6h5m5 0h8M3 12h12m5 0h1M3 18h2m5 0h11M13 6a2.5 2.5 0 1 1-5 0 2.5 2.5 0 1 1 5 0M20 12a2.5 2.5 0 1 1-5 0 2.5 2.5 0 1 1 5 0M10 18a2.5 2.5 0 1 1-5 0 2.5 2.5 0 1 1 5 0",
  focus: "M8 3H3v5M16 3h5v5M8 21H3v-5m13 5h5v-5M15 12a3 3 0 1 1-6 0 3 3 0 1 1 6 0",
  select: "M5 3 8 21l4-7 8-3Z",
  place: "M3 4h12v10H3ZM13 18h8M17 14v8",
  orbit: "M21 12a9 5 0 1 1-18 0 9 5 0 1 1 18 0M12 3q4 0 4 9t-4 9-4-9 4-9",
  pan: "M12 2v20M2 12h20M9 5l3-3 3 3M9 19l3 3 3-3M5 9l-3 3 3 3M19 9l3 3-3 3",
  erase: "m2 14 11-11 9 8-9 10H9Zm5-5 9 9m-6 3h12",
  duplicate: "M9 9h12v12H9ZM5 15H3V3h12v2",
  rotate: "M5 12a7 7 0 1 0 2-5L3 11m0-6v6h6",
  delete: "M3 6h18M9 6V3h6v3M6 6l1 15h10l1-15m-8 4v7m4-7v7",
  upload: "M12 17V3M6 9l6-6 6 6M3 15v6h18v-6",
  download: "M12 3v14m-6-6 6 6 6-6M3 15v6h18v-6",
  clock: "M21 12a9 9 0 1 1-18 0 9 9 0 1 1 18 0M12 7v5l4 2",
  flag: "M5 21V3l7 2 8-2v10l-8 2-7-2",
  ribbon: "M12 2 5 9l7 8 7-8ZM12 17l-2 2 3 3M5 9h14",
  check: "m4 12 5 5 11-11",more: "M5 12h.5m6 0h.5m6 0h.5",
  save: "M4 4h13l3 3v13H4ZM8 4v5h8V4M8 20v-6h8v6",
  help: "M21 12a9 9 0 1 1-18 0 9 9 0 1 1 18 0M9 9q0-4 4-3t0 6l-1 2M12 17v.2"
};
export const icon = (id) => '<svg class="icon" viewBox="0 0 24 24" fill="' +
  (id==="play"?"currentColor":"none") + '" stroke="currentColor" stroke-width="' +
  (id==="pause"?4:2.15) + '" stroke-linejoin="round" stroke-linecap="round" aria-hidden="true"><path d="' + paths[id] + '"/></svg>';

export const plural=(n,name)=>n+" "+name+(n===1?"":"s");
export const esc = value => String(value).replace(/[&<>"']/g, c => ({
  "&":"&amp;", "<":"&lt;", ">":"&gt;", '"':"&quot;", "'":"&#39;"
})[c]);
export const clock = seconds => {
  const hundredths=Math.floor(seconds*100+.0001);
  return [Math.floor(hundredths/6000),Math.floor(hundredths/100)%60,hundredths%100]
    .map(n=>String(n).padStart(2,"0")).join(":").replace(/:(\d+)$/,".$1");
};
export function button(id,label,style="bare",glyph=id,value=null) {
  return '<button class="'+style+'" data-act="'+id+'"'+(value===null?"":' data-v="'+esc(value)+'"')+
    ' title="'+esc(label)+'" aria-label="'+esc(label)+'">'+(glyph?icon(glyph):"")+
    (style.includes("icon-only")?"":esc(label))+'</button>';
}

function windCard(i){
  const sky=["#6be1f4","#ffdb60","#ffa9aa","#554997"][i];
  const sea=["#278dac","#17a3ae","#9a62be","#342767"][i];
  const band=["#ff603d","#13bda7","#a550ee","#f3599f"][i];
  return '<svg aria-hidden="true" viewBox="0 0 88 70">'+
    '<rect width="88" height="70" fill="'+sky+'"/><circle cx="71" cy="13" r="9" fill="#fff4b6"/>'+
    '<path fill="#fff" opacity=".92" d="M1 16q3-6 10-3 6-8 12 0 6-1 8 4H1ZM63 41q4-8 8-4 7-10 11-2 6-1 9 6Z"/>'+
    '<path d="M0 47q24-5 46 1t42-1v23H0Z" fill="'+sea+'"/>'+
    '<path d="M27 52 16 61l-1-9-11-4 19-5M61 52l11 9 1-9 11-4-19-5" fill="'+band+'"/>'+
    '<circle cx="44" cy="34" r="23" fill="none" stroke="#253554" stroke-width="11"/>'+
    '<circle cx="44" cy="34" r="23" fill="none" stroke="'+band+'" stroke-width="7"/>'+
    '<circle cx="44" cy="34" r="23" fill="none" stroke="#fffceb" stroke-width="7" stroke-dasharray="5 13.06"/>'+
    '<path d="m44 20 10 14-10 13-10-13Z" fill="#ffd339" stroke="#ee782f" stroke-width="2"/>'+
    '<path d="M44 23v20l-7-9Z" fill="#fff6b5"/></svg>';
}
export function postcard(i) {
  if(i>=4)return windCard(i-4);
  const sky=["#5ed9f4","#ffb0a4","#ffd763","#7061c5"][i];
  const floor=["#1eaace","#bd70a0","#65c4aa","#4456a2"][i];
  const mountain=["#21b69f","#f17e61","#fc9b53","#6752ab"][i];
  const flags=["#ff5a53","#8652b5","#16b9ac","#f8579b"];
  return '<svg aria-hidden="true" viewBox="0 0 88 70">' +
    '<rect width="88" height="70" fill="'+sky+'"/><circle cx="65" cy="19" r="10" fill="#fffaad"/>' +
    '<path fill="#fff" opacity=".8" d="M1 13q3-6 8-3 6-9 12 0 8-2 9 4H1ZM54 32q1-5 5-4 2-6 7-3 7-10 12 1 5-1 8 6Z"/>' +
    '<path fill="'+mountain+'" d="M-12 64 23 22l20 23 11-9 15 13 17-11 8 26Z"/>' +
    '<path fill="'+floor+'" d="M0 51q27-5 46 0t42-2v21H0Z"/>' +
    '<path fill="#263457" d="m16 48 27-8 27 8v6l-27 9-27-9Z"/>' +
    '<path fill="#fff7df" d="m16 48 27-8 27 8-27 9Z"/>' +
    '<path stroke="#253456" stroke-width="3" stroke-linecap="round" d="M39 48V12"/>'+
    '<path fill="'+flags[i]+'" d="M41 13q13-5 22 3l-4 5 3 7q-11-7-21-2Z"/></svg>';
}

export function card(i) {
  return '<button data-act="trail" data-v="'+i+'" aria-label="'+trails[i]+'">'+postcard(i)+
    '<span><small>Course 0'+(i%4+1)+'</small>'+trails[i]+'</span></button>';
}

export const kitColors=[1,4,3,0,6,5,2,0,2,4,1,3,1,6,3,3];

function sceneryStamp(i, paint){
  const drawings=[
    '<path d="m28 32-3-7h14l-3 7" fill="none" stroke="#27385a" stroke-width="2"/>'+
    '<path d="M32 31C9 13 21 2 32 2s23 11 0 29Z" fill="'+paint+'"/>'+
    '<path d="M32 30C23 14 27 5 32 2c5 3 9 12 0 28Z" fill="#fff6dd"/>'+
    '<rect x="26" y="32" width="12" height="9" rx="3" fill="#a46041"/>'+
    '<rect x="25" y="31" width="14" height="3" rx="1" fill="#29385b"/>',
    '<path d="M37 23 57 10l-3 11 4 10-19-5ZM22 14 34 8l1 11ZM20 26l13 9 1-11Z" fill="#ffaa35"/>'+
    '<path d="M8 23C8 6 31 9 48 22 29 35 8 37 8 23Z" fill="'+paint+'"/>'+
    '<path d="M25 12q5 10 0 19l5-1q5-7 0-17Z" fill="#fff5d8"/>'+
    '<circle cx="17" cy="20" r="5" fill="white"/><circle cx="16" cy="20" r="3" fill="#27385a"/>',
    '<path fill="#2b967c" d="M15 33h34l-16 10Z"/><ellipse fill="#93db71" cx="32" cy="33" rx="17" ry="4"/>'+
    '<path d="m23 33 3-18h12l3 18Z" fill="#fff0ca"/><path fill="'+paint+'" d="m21 18 11-16 11 16Z"/>'+
    '<path d="m19 8 26 20M44 6 20 30" stroke="#324067" stroke-width="3"/>'+
    '<path d="M29 34v-7a3 3 0 0 1 6 0v7Z" fill="#243459"/><circle cx="32" cy="18" r="4" fill="#ffc42f"/>'
  ];
  return '<svg class="stamp" aria-hidden="true" viewBox="0 0 64 45">'+drawings[i-9]+'</svg>';
}
export function stamp(i,slot=kitColors[i]??0) {
  const paint=ink[slot];
  if(i===14) return '<svg class="stamp" aria-hidden="true" viewBox="0 0 64 45">'+
    '<path fill="#243459" d="M6 26 32 18 58 26v8L32 42 6 34Z"/>'+
    '<path fill="'+paint+'" d="M6 25 32 17 58 25v6L32 39 6 31Z"/>'+
    '<ellipse fill="#fff8e0" cx="32" cy="27" rx="15" ry="6"/>'+
    '<path d="M16 26V6h25M16 14l14-8" stroke-linejoin="round" stroke-linecap="round" fill="none" stroke="#243459" stroke-width="4"/>'+
    '<circle cx="34" cy="25" r="4" fill="#ff5456"/>'+
    '<path d="M25 19Q25 8 34 8t9 11l3 4H22Z" fill="#ffa821" stroke="#bd7123" stroke-width="1.5"/>'+
    '<path d="M26 19h16M29 16l1-3" stroke="#fff189" stroke-width="3" stroke-linecap="round"/></svg>';
  if(i===15) return '<svg class="stamp" aria-hidden="true" viewBox="0 0 64 45">'+
    '<path fill="#243459" d="m3 21 38-15 20 9v7L23 39 3 29Z"/>'+
    '<path fill="'+paint+'" d="m3 21 38-15 20 9v5L23 36 3 27Z"/>'+
    '<path fill="#ffffff73" d="m3 21 38-15 20 9-38 16Z"/>'+
    '<path d="m11 18 20 10m-13-13 20 10m-13-13 20 10m-13-13 20 10" stroke="#243459" stroke-width="2"/>'+
    '<path d="m4 21 37-14m-18 24 37-16" stroke="white" stroke-width="2.5"/>'+
    '<path d="M6 16v9m17 1v11M41 3v8m17 0v10" stroke="#243459" stroke-width="4" stroke-linecap="round"/>'+
    '<path d="M6 16v1m17 9v1M41 3v1m17 7v1" stroke="#ffce42" stroke-width="5" stroke-linecap="round"/></svg>';
  if (i===13) return '<svg class="stamp" aria-hidden="true" viewBox="0 0 64 45">'+
    '<path stroke="#16284d" stroke-width="4" stroke-linecap="round" d="M7 6v33m50-33v33"/>'+
    '<path stroke="#fff9ed" stroke-width="4" stroke-dasharray="3 6" d="M7 9v29m50-29v29"/>'+
    '<path fill="#243555" d="m4 20 28-10 28 10v8L32 38 4 28Z"/>'+
    '<path fill="'+paint+'" d="m4 19 28-10 28 10v6L32 35 4 25Z"/>'+
    '<path fill="#ffffff60" d="M4 19 32 9l28 10-28 10Z"/>'+
    '<ellipse cx="32" cy="19" rx="14" ry="6" fill="#213557" stroke="#213557" stroke-width="4"/>'+
    '<ellipse cx="32" cy="19" rx="13" ry="5" fill="none" stroke="#fffaf1" stroke-width="4"/>'+
    '<path stroke="#ff5445" stroke-width="4" d="M18 19h5m9-7v4m9 3h5m-14 3v4"/>'+
    '<circle cx="7" cy="5" r="3" fill="#ffbe28"/><circle cx="57" cy="5" r="3" fill="#ffbe28"/></svg>';
  if (i===12) return '<svg class="stamp" aria-hidden="true" viewBox="0 0 64 45">'+
    '<path d="m16 21-11 8 2-7-4-4 13 1m32 2 11 8-2-7 4-4-13 1" fill="'+paint+'"/>'+
    '<circle cx="32" cy="22" r="17" fill="none" stroke="#27385a" stroke-width="8"/>'+
    '<circle cx="32" cy="22" r="17" fill="none" stroke="'+paint+'" stroke-width="5"/>'+
    '<circle cx="32" cy="22" r="17" fill="none" stroke="white" stroke-width="5" stroke-dasharray="3 10.35"/>'+
    '<path d="m32 13 6 9-6 9-6-9Z" fill="#ffc521"/><path fill="#fff6c4" d="m32 17 3 5-3 3Z"/></svg>';
  if (i>=9) return sceneryStamp(i,paint);
  const detail=[
    '<path fill="#fff6dd" d="M12 19 32 12l20 7-20 7Z"/>',
    '<ellipse cx="32" cy="19" rx="14" ry="6" fill="#233453"/><ellipse cx="32" cy="18" rx="10" ry="4" fill="white"/>',
    '<path stroke="white" stroke-width="3" fill="none" d="M25 15l-7 3 7 4m14-7 7 3-7 4"/>',
    '<path stroke="#27385a" stroke-width="3" d="M29 23V2"/><path fill="#ff5b55" d="M30 3h15l-3 5 3 6H30Z"/>',
    '<path fill="#fff4cc" d="M10 19 32 11l22 8-22 8Z"/><path stroke="#bb7541" stroke-dasharray="2 2" d="m22 15 20 8"/>',
    '<path stroke="white" stroke-width="3" fill="none" d="M32 23V7m-7 7 7-7 7 7"/>',
    '<path stroke="white" stroke-width="3" fill="none" d="m22 20 10-4 10 4m-20 4 10-4 10 4"/>',
    '<path fill="white" d="m25 13 16 6-16 6Z"/>',
    '<path stroke="#27385a" stroke-width="3" fill="none" d="M18 20V6h28v14"/><path stroke="white" stroke-width="2" stroke-dasharray="3" d="M20 6h26"/>'
  ][i];
  return '<svg class="stamp" aria-hidden="true" viewBox="0 0 64 45">' +
    '<path fill="#263457" d="m5 19 27-8 27 8v11l-27 10-27-10Z"/>' +
    '<path fill="'+paint+'" d="m4 18 28-10 28 10v9l-28 10-28-10Z"/>' +
    '<path fill="#ffffff55" d="M4 18 32 8l28 10-28 10Z"/>'+detail+'</svg>';
}
