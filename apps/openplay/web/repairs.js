// A repair has a small kit and a real flight at the end. The course,
// legal parts, suggested positions and landing checks come from Rust.
import { stamp, icon, button, esc } from "./art.js";
import { draft } from "./storage.js";

const jobs=[
  ["Pier Post","Bridge the missing span","Deck or paper",0],
  ["Orchard Lift","Reach the high flag","Spring or updraft",1],
  ["Citrus Strait","Carry a glide across the strait","Wind hoop",12],
  ["Night Shift","Mend both crossings","Bridge and hoop",0]
];

export function board(log){
  const total=log.badges.filter(Boolean).length;
  const rows=jobs.map(([name,goal,parts,kind],i)=>{
    const passed=log.badges[i];
    const old=draft(i);
    const progress=old?.damaged?"Check draft":passed?"Repaired":old?.installed?"Resume":parts;
    return '<button class="flight-row job-card" data-act="job" data-v="'+i+'">'+
      '<span class="job-mark">'+stamp(kind)+(i===3?stamp(12):"")+'</span>'+
      '<span class="flight-info">'+name+'<small>'+goal+'</small>'+
      '<small class="job-kit">'+progress+'</small></span>'+icon(passed?"check":"arrow")+'</button>';
  }).join("");
  return '<div class="flight-total">'+icon("spanner")+'<div><h3>'+total+' of 4 repaired</h3>'+
    '<small>'+(total===4?"Clockwork colors earned":"Earn the Clockwork colors")+
    '</small></div></div><p>Choose a job, fit the missing parts and fly the route. Use every new part to earn a badge.</p>'+
    rows+(total===4?button("outfit","Pilot colors","navy","helmet"):"");
}

export function brief(job){
  const [name,goal,kit]=jobs[job.id];
  const hint=job.remaining?"Choose a part to place it on the grid. Or choose Hint to preview one possible solution.":
    "Start a test flight. Land on each new platform or pass through the hoop, touch the flag and finish.";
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
  const count=job.used+" of "+job.budget+" parts used";
  const next=log.badges.findIndex(pass=>!pass);
  const message=badge?"Every new part worked. This crossing is open again.":
    job.remaining?"Return to the editor and fit all the missing parts.":
    "Fly through your hoop or land on your new platform. A ribbon alone won’t earn the badge.";
  return '<div class="score job-score"><small>'+esc(jobs[job.id][0])+' · '+count+
    '</small><b>'+heading+'</b></div><p>'+message+'</p>'+prize+
    (badge&&next>=0?button("job","Next · "+jobs[next][0],"primary","arrow",next):"")+
    (!badge&&!job.remaining?button("restart","Fly again","primary","restart"):"")+
    button("back-edit","Return to editor",job.remaining?"primary":"outline","brush")+
    button("jobs","All repairs","navy","spanner")+
    (result?.saved===false?"<small>Badges are available until you leave this page.</small>":"");
}
