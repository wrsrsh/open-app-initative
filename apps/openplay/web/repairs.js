// A repair has a small kit and a real flight at the end. The course,
// legal parts, suggested positions and landing checks come from Rust.
import { stamp, icon, button, esc, plural } from "./art.js";
import { draft } from "./storage.js";

const jobs=[
  ["Pier Post","Bridge the missing span","Deck or paper",[0]],
  ["Orchard Lift","Reach the high flag","Spring or updraft",[1]],
  ["Citrus Strait","Carry a glide across the strait","Wind hoop",[12]],
  ["Night Shift","Mend both crossings","Bridge and hoop",[0,12]],
  ["Bell Pier","Ride up to the high flag","Tide lift",[13]],
  ["Seaglass Bend","Board a shuttle and a lift","Shuttle and Tide lift",[2,13]],
  ["Twin Locks","Climb two steps over the bay","Two Tide lifts",[13,13]],
  ["Moonlight Freight","Reopen the night mail route","Deck, lift and hoop",[0,13,12]]
];

export function board(log,chapter){
  const offset=chapter*4;
  const total=log.badges.slice(offset,offset+4).filter(Boolean).length;
  const award=chapter?"Beacon":"Clockwork";
  const tabs=["Workshop","Harbor"].map((name,i)=>
    '<button data-act="chapter" data-v="'+i+'" aria-pressed="'+(i===chapter)+'">'+
    icon(i?"wave":"spanner")+name+'</button>').join("");
  const rows=jobs.slice(offset,offset+4).map(([name,goal,parts,kit],id)=>{
    const i=offset+id;
    const passed=log.badges[i];
    const old=draft(i);
    const installed=Number.isInteger(old?.installed)?old.installed:0;
    const progress=old?.damaged?"Check draft":passed?"Repaired":
      installed>0&&installed<=kit.length?"Resume · "+installed+"/"+kit.length:parts;
    return '<button class="flight-row job-card" data-act="job" data-v="'+i+'">'+
      '<span class="job-mark" data-size="'+kit.length+'">'+kit.map(stamp).join("")+'</span>'+
      '<span class="flight-info">'+name+'<small>'+goal+'</small>'+
      '<small class="job-kit">'+esc(progress)+'</small></span>'+icon(passed?"check":"arrow")+'</button>';
  }).join("");
  const note=chapter?"Fit the missing parts, then use every one. Jump from a rising lift when its gauge turns gold.":
    "Choose a job, fit the missing parts and fly the route. Use every new part to earn a badge.";
  return '<div id="chapters" role="group" aria-label="Repair jobs">'+tabs+'</div>'+
    '<div class="flight-total">'+icon(chapter?"wave":"spanner")+'<div><h3>'+total+' of 4 repaired</h3>'+
    '<small>'+(total===4?award+" colors earned":"Earn the "+award+" colors")+
    '</small></div></div><p>'+note+'</p>'+rows+
    (total===4?button("outfit","Pilot colors","navy","helmet"):"");
}

export function advice(id){
  return [
    "Land on your repair.", "Ride your lift to the flag.",
    "Glide through the hoop.", "Land on the bridge and fly through the hoop.",
    "Ride the lift. Jump when the gauge turns gold.",
    "Catch the shuttle. Use the lift after the flag.",
    "Ride both lifts. Jump on gold.",
    "Use your bridge, lift and hoop. Visit both flags."
  ][id];
}

export function brief(job){
  const [name,goal,kit]=jobs[job.id];
  const hint=job.remaining?"Place a part on the grid or choose Hint to see a suggested spot.":
    advice(job.id)+" Fly all the way to the arch.";
  return '<div class="line"><h3>'+name+'</h3><b>'+job.installed+'/'+job.budget+'</b></div>'+
    '<p>'+goal+' · '+kit+'</p><p>'+hint+'</p>';
}

export function jobMenu(job){
  return brief(job)+'<p>Progress saves here. A copy opens the whole course for editing.</p>'+
    button("close","Keep building","primary","brush")+
    button("copy-job","Copy to My worlds","outline","duplicate")+
    '<div class="columns">'+button("download","Get .kite","outline","download")+
    button("help","Editor guide","outline","help")+'</div>'+
    button("jobs","All repairs","navy","spanner")+
    button("reset-job","Start over","bare danger","restart",job.id);
}

export function confirmReset(id,broken){
  const note=broken?"This browser can’t read the saved repair. Starting over will replace that draft.":
    "Starting over removes your parts from this draft. Any badges and copies in My worlds stay with you.";
  return '<h3>'+jobs[id][0]+'</h3><p>'+note+'</p>'+
    button("close","Cancel","primary","close")+
    button("reset-confirm","Start over","outline danger","restart",id);
}

export function finishJob(job,log,result,prize){
  const badge=job.certified;
  const heading=badge?"Route restored!":"Try another flight";
  const count=job.used+" of "+plural(job.budget,"part")+" used";
  const next=log.badges.findIndex((pass,i)=>!pass&&Math.floor(i/4)===Math.floor(job.id/4));
  const message=badge?"Every new part worked. This crossing is open again.":
    job.remaining?"Return to the editor and fit all the missing parts.":
    "Land on every new platform and fly through any new hoops. A ribbon alone won’t earn the badge.";
  return '<div class="score job-score"><small>'+esc(jobs[job.id][0])+' · '+count+
    '</small><b>'+heading+'</b></div><p>'+message+'</p>'+prize+
    (badge&&next>=0?button("job","Next · "+jobs[next][0],"primary","arrow",next):"")+
    (!badge&&!job.remaining?button("restart","Fly again","primary","restart"):"")+
    button("back-edit","Return to editor",job.remaining?"primary":"outline","brush")+
    button("jobs","All repairs","navy","spanner")+
    (result?.saved===false?"<small>Badges are available until you leave this page.</small>":"");
}
