import { icon } from "./icons.js";

export const species = ["Lantern moth", "Reed teal", "Rusttail fox", "Arch owl"];
const habitat = ["At a lantern", "On the lake", "By the old jetty", "Above the arch"];
const absent = ["Set a lamp in the open", "Clear the lake surface", "Open a clearing", "Clear a high perch"];

// A small, field illustration fits even the narrowest cards.
const stamps = [
  ["....G......G....",
   ".....K....K.....",
   ".RRR..KKKK..RRR.",
   ".RYRR.KYYK.RRYR.",
   "ROOOORRKKRROOOOR",
   "ROKOYYRKKRYYOKOR",
   "ROOOWWRYYRWWOOOR",
   ".RRRRRRKKRRRRRR.",
   "...ROORKKROOR...",
   "..RRYOR..ROYRR..",
   "..RWRR....RRWR..",
   "...R........R..."],
  [".....TTTT.......",
   "....TFFFFT......",
   "....FWWKFF......",
   "..GGGGKKFF......",
   ".GGOGGFFFF......",
   ".....FWWWF....KK",
   "....WRRRRBBBBBK.",
   "...WWRRRKKKKKBB.",
   "...WWWWKBLLLBK..",
   "....BBBBBBBBB...",
   ".TT..TTTTT..TTT.",
   ".....TTT.TTT...."],
  ["..KK........KK..",
   "..KRR......RRK..",
   "..ROWOOOOOOWOR..",
   "..ROOOOOOOOOOR..",
   "..OOOOOOOOOOOO..",
   "..OOKWWOOOOWKO..",
   ".WOKKKOOOOOKKKW.",
   ".WWWOOOWWOOOWWW.",
   "..WWWWKKKKWWWW..",
   "....WWWKKWWW....",
   ".....RRWWRR.....",
   "......WWWW......"],
  ["..L..........L..",
   "..LL.LLLLLL.LL..",
   "..LPPPPPPPPPPL..",
   "..LWWWWLLWWWWL..",
   "..WGGGGWWGGGGW..",
   "..WGKKGWWGKKGW..",
   "..WGKKGYYGKKGW..",
   "..LWWWWGGWWWWL..",
   ".PLPWWWWWWWWPLP.",
   ".PLWPWPPWWPWWLP.",
   "..LLWWWWWWWWLL..",
   "....GG....GG...."]
];
const inks = {G:"#ffb339",Y:"#ffe675",K:"#241929",R:"#b83023",O:"#ef6825",W:"#ffefd5",
  F:"#106764",T:"#41b796",B:"#99725c",L:"#423e73",P:"#9395ce"};
function stamp(id) {
  const lines={};
  stamps[id].forEach((row,y)=>[...row].forEach((ch,x)=>{
    if (inks[ch]) lines[ch]=(lines[ch]||"")+"M"+x+" "+y+"h1v1h-1Z";
  }));
  return '<svg aria-hidden="true" viewBox="0 0 16 12" shape-rendering="crispEdges">'+
    Object.entries(lines).map(([ch,path])=>'<path fill="'+inks[ch]+'" d="'+path+'"/>').join("")+'</svg>';
}

function firstDay({day,minute,sky}) {
  const clock=n=>String(n).padStart(2,"0");
  return "Day "+day+" · "+clock(Math.floor(minute/60))+":"+clock(minute%60)+" · "+["Clear","Rain","Snow"][sky];
}

export function wildlifePage(entries) {
  const count=entries.filter(a=>a.day).length;
  const hint=count===4 ? "Fireflies now gather at the moth’s lantern after dusk." :
    "Follow a trail and use the field camera. Log all four sightings to bring fireflies to the valley.";
  const cards=entries.map(({id,day,center,...note})=>{
    const title=species[id];
    const text=center ? day ? firstDay({day,...note}) : habitat[id] : absent[id];
    const verb=day ? "Visit" : "Trail";
    return '<button class="ghost animal-card" data-action="wild-walk" data-value="'+id+'" '+
      (center ? "" : "disabled")+'><span class="stamp">'+stamp(id)+'</span><span><b>'+title+
      '</b><small>'+text+'</small></span><strong>'+verb+icon(day?"arrow":"pin")+'</strong></button>';
  });
  return '<div class="spread"><span>'+hint+'</span><strong class="sightings">'+count+' / 4</strong></div>'+
    '<div class="stack">'+cards.join("")+'</div><button class="ghost" data-action="wild-photo">'+
    icon("camera")+'Use field camera here</button>';
}
