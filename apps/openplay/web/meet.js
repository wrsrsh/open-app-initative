import { button, esc } from "./art.js";

const nameOf=(log,id)=>log.outfits[id].name;

function helmet(log,id) {
  const [coat,trim]=log.outfits[id].paint;
  return '<svg class="party-cap" aria-hidden="true" viewBox="0 0 64 60">'+
    '<g fill="'+coat+'" stroke="#1c3358" stroke-width="2.8" stroke-linejoin="round">'+
    '<path d="M9 38V26a23 22 0 0 1 46 0v12z"/>'+
    '<path fill="'+trim+'" d="M27 4q5-3 10 0l4 21H23ZM9 30Q0 27 3 43q1 6 11 4zm46 0q9-3 6 13-1 6-11 4z"/>'+
    '<path fill="#fff9e5" d="M9 30q3-9 23-9t23 9q3 25-23 25T9 30Z"/>'+
    '<path fill="#1c3358" d="M16 31q15-6 32 0 2 15-16 15T16 31Z"/>'+
    '<path fill="'+trim+'" d="m25 46 7-4 7 4-7 5z"/></g>'+
    '<path stroke="#f4fcff" d="M24 34v4m16-4v4" stroke-width="4" stroke-linecap="round"/>'+
    '<path d="M16 18q2-5 6-6" fill="none" stroke="#fff" stroke-width="3" stroke-linecap="round" opacity=".86"/></svg>';
}

export function partySetup(name,state,log) {
  const colors=log.outfits.slice(0,4).map((pilot,id)=>
    '<div '+(id>1?"hidden":"")+'>'+helmet(log,id)+'<b>'+esc(pilot.name)+'</b></div>'
  );
  return '<div class="line"><h3>'+esc(name)+'</h3><small>One device</small></div>'+
    '<div id="team">'+colors.join("")+'</div>'+
    '<div class="meet-options"><label>Pilots<select id="party-count"><option>2</option><option>3</option><option>4</option></select></label>'+
    '<label>Scoring<select id="party-rule"><option value="0">Sprint</option>'+
    (state.ribbons?'<option value="1">Ribbon Rally</option>':"")+'</select></label></div>'+
    '<p id="party-hint" hidden>Add two seconds for each missed ribbon.</p>'+
    '<p id="sprint-hint">Fastest finish wins the round.</p>'+
    '<p>Pass the device after each flight. Tied pilots share the win. Personal records stay separate.</p>'+
    (state.ribbons?"":'<small>Add a ribbon in the editor to unlock Ribbon Rally.</small>')+
    button("party-start","Start with "+nameOf(log,0),"primary","play");
}

// Match placings use 120 Hz ticks. Three decimals keep consecutive ticks
// distinct even when the ordinary race clock shows identical hundredths.
const time=ticks=>{
  const minutes=Math.floor(ticks/7200);
  const seconds=(ticks%7200/120).toFixed(3);
  return (minutes ? minutes+":"+seconds.padStart(6,"0") : seconds+"s");
};

export function results(name,meet,log) {
  const {pilots,pilot,round,leader,ribbons,rule}=meet;
  const complete=pilot<0;
  const top=pilots.filter(p=>p.state===2 && p.total===pilots[leader]?.total);
  const heading=complete ? (top.length===1 ? nameOf(log,leader)+" wins!" :
    top.length ? "Shared victory!" : "No finishers") : "Pass to "+nameOf(log,pilot);
  const heroes=complete ? top.map(p=>p.id) : [pilot];
  const best=leader<0 ? "Set the first time" : "Time to beat · "+nameOf(log,leader)+" · "+time(pilots[leader].total);
  const race=rule ? "Ribbon Rally" : "Sprint";
  const hero='<div class="handoff">'+heroes.map(id=>helmet(log,id)).join("")+
    '<strong>'+esc(heading)+'</strong><small>'+esc(complete ? race+" · "+name : best)+'</small></div>';
  const sent=pilots.filter(p=>p.state).sort((a,b)=>b.state-a.state || a.total-b.total || a.id-b.id);
  const rows=sent.map(p=>{
    const award=top.includes(p);
    const delta=p.total-p.ticks;
    const line=p.state===1 ? "Retired" : (ribbons?
      (ribbons-p.misses)+"/"+ribbons+(ribbons===1?" ribbon":" ribbons") : p.falls+(p.falls===1?" return":" returns"))+
      (delta?" · +"+delta/120+"s":"");
    return '<div class="result-row'+(award?" medal":"")+'">'+helmet(log,p.id)+
      '<span><b>'+esc(nameOf(log,p.id))+'</b><small>'+line+'</small></span>'+
      '<time>'+(p.state===2 ? time(p.total) : "—")+'</time>'+
      '<strong aria-label="'+p.wins+' wins">★ '+p.wins+'</strong></div>';
  });
  const action=complete?button("another-round","Rematch","primary","restart"):
    button("next-pilot","Fly as "+nameOf(log,pilot),"primary","play");
  return '<div class="line"><h3>Round '+round+'</h3><small>'+sent.length+' / '+pilots.length+' pilots</small></div>'+
    hero+action+'<div class="result-list">'+rows.join("")+'</div>'+
    (complete?button("home","Course gallery","bare","home"):button("leave-meet","End match","bare","home"));
}

export function confirmPartyAction(retire,meet,log) {
  return '<p>'+(retire ? esc(nameOf(log,meet.pilot))+" will have no time for this round." :
    "The podium and replays from this match will be cleared. Your course and personal records will stay saved.")+
    '</p>'+button("close","Go back","primary","arrow")+
    (retire?button("retire-pilot","Retire pilot","outline","group"):button("home","End match","outline","home"));
}

export function splitNotice(ticks,id) {
  const amount=(Math.abs(ticks)/120).toFixed(3)+"s";
  return "Flag "+id+" · "+(ticks<0 ? amount+" ahead" : ticks>0 ? amount+" behind" : "Level");
}
