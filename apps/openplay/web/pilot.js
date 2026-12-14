// The passport refers to the same course checksums as the race records.
// A player upgrading with existing times keeps credit for those finishes.
import { trails, courseId } from "./engine.js";
import * as store from "./storage.js";

const colors = ["Coral","Mint","Orchid","Marigold","Bluebird","Firefly","Starlight","Pinwheel","Moonbeam","Clockwork","Beacon"];

// Only retain the fields needed for the log. Load a replay when starting a race.
function summary(record,total){
  if(!record)return null;
  return {
    seconds:record.seconds, clean:record.clean===true,
    ribbons:Math.min(total,Math.max(0,Number(record.bestRibbons)|0))
  };
}

export function pilotLog(engine){
  const routes=trails.map((name,i)=>{
    engine.open(courseId(i),0);
    const key=store.signature(engine), total=engine.state().ribbons;
    return {name,key,total,result:summary(store.record(key),total)};
  });
  let school=store.graduated();
  const badges=Array.from({length:8},(_,id)=>store.repaired(id));
  const tour=(n=0)=>routes.slice(n*4,n*4+4);
  const finished=n=>tour(n).filter(r=>r.result).length;
  const clean=n=>tour(n).filter(r=>r.result?.clean).length;
  function requirement(i){
    if(i===4&&!school)return "Complete Flight school";
    if(i===5&&finished()<4)return "Finish all four Sky trails";
    if(i===6&&clean()<4)return "Fly all four Sky trails clean";
    if(i===7&&finished(1)<4)return "Finish the Wind Tour";
    if(i===8&&clean(1)<4)return "Fly the Wind Tour clean";
    if(i===9&&!badges.slice(0,4).every(Boolean))return "Finish the four Workshop jobs";
    if(i===10&&!badges.slice(4).every(Boolean))return "Finish the four Harbor jobs";
    return "";
  }
  function unlocked(i){
    return Number.isInteger(i)&&i>=0&&i<colors.length&&!requirement(i);
  }
  const outfits=colors.map((name,i)=>({name,paint:engine.swatch(i)}));
  function finish(state,learning,job){
    const prior=colors.map((_,i)=>unlocked(i));
    let result;
    if(job){
      if(!job.certified)return {earned:[]};
      badges[job.id]=true;
      result={saved:store.write("badge."+job.id,true)};
    }else if(learning){
      school=true;
      result={saved:store.write("school",true)};
    }else{
      const key=store.signature(engine);
      result=store.complete(key,state,engine);
      const route=routes.find(r=>r.key===key);
      if(route)route.result=summary(result.data,route.total);
    }
    const earned=colors.filter((_,i)=>!prior[i]&&unlocked(i));
    return {...result,earned};
  }
  return {routes,tour,badges,outfits,finished,clean,unlocked,requirement,finish};
}
