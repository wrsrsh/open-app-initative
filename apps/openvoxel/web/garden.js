import { names } from "./engine.js";
import { icon } from "./icons.js";

export const blooms = ["Amber poppy","Glass bells","Timber lily"];
export const gardenErrors = ["","The bed has changed. Reopen the garden.","Get within ten blocks of this bed.",
  "Clear two blocks above the center.","Harvest a flower to make room.","This bed is planted.",
  "The flower is still growing.","Make room for the full harvest in your satchel."];

const petals = [
  '<path fill="#ec3642" d="M4 5h3V2h5v1h3v3h2v5h-3v2H7v-1H4Z"/>'+
  '<path fill="#ff8461" d="M4 5h3v3H4zm4-3h4v2H8zm5 4h4v3h-4z"/>'+
  '<path fill="#842048" d="M7 6h6v5H7z"/><path fill="#ffcd33" d="M8 7h4v3H8z"/>',
  '<path fill="#498677" d="M9 2h2v4H7v3H5V5h4zm2 1h5v4h-2V5h-3z"/>'+
  '<path fill="#5290fa" d="M4 7h4v5H4zm9-2h4v5h-4z"/>'+
  '<path fill="#73dfef" d="M3 9h6v3H3zm9-2h6v3h-6z"/>'+
  '<path fill="#e1ffff" d="M2 11h8v2H2zm9-2h8v2h-8z"/>'+
  '<path fill="#fff5ba" d="M5 13h2v2H5zm9-2h2v2h-2z"/>',
  '<path fill="#ed8233" d="M2 5h3v1h3v2h4V6h3V5h3v4h-3v2h-2v2H7v-2H5V9H2z"/>'+
  '<path fill="#ffce37" d="M1 4h4v2H1zm3 2h4v2H4zm3 2h6v3H7zm5-2h4v2h-4zm3-2h4v2h-4z"/>'+
  '<path fill="#fff3ad" d="M8 4h1v4H8zm3 0h1v4h-1z"/>'+
  '<path fill="#ff9c23" d="M7 2h2v3H7zm4 0h2v3h-2z"/>'
];
function portrait(id) {
  return '<svg aria-hidden="true" viewBox="0 0 20 22" shape-rendering="crispEdges">'+
    '<path fill="#5fa440" d="M9 5h2v16H9zM3 14h4v1h2v4H6v-2H3z"/>'+
    '<path fill="#a5e466" d="M11 17h2v-2h4v3h-2v1h-4z"/>'+petals[id]+
    '<path fill="#ffae59" d="M6 20h8v2H6z"/></svg>';
}

function record(picked) {
  const list=blooms.map((name,i)=>{
    const done=!!(picked & (1<<i));
    return '<span role="img" class="medallion'+(done?" picked":"")+'" aria-label="'+name+(done?" collected":" remaining")+
      '" title="'+name+'">'+portrait(i)+(done?icon("check"):"")+'</span>';
  }).join("");
  const n=[0,1,2].filter(i=>picked & (1<<i)).length;
  return '<div class="bee-book"><div>'+list+'</div><span><b>'+
    (picked===7?"Honeybees · +1":"Harvests · "+n+" / 3")+'</b><small>'+
    (picked===7?"Bees visit your plants and bring one extra block.":"Harvest all three flowers to attract honeybees.")+
    '</small></span></div>';
}

function chooser(plot) {
  if(plot.planted>=plot.limit)return '<p>Harvest one of your '+plot.limit+' plants to make room.</p>';
  const extra=plot.picked===7?1:0;
  const prices=["Amber × "+(1+extra)+" · +1 in rain","Skyglass × "+(2+extra)+" · +2 in snow","Fir × "+(3+extra)+" · any weather"];
  return '<p>Choose a free seed. Rain or snow forms a bud. The flower opens at the next dawn.</p>'+
    '<div class="stack choices">'+blooms.map((name,id)=>
      '<button class="ghost seed" data-action="plant" data-value="'+id+'"><span>'+portrait(id)+'</span>'+
      '<span><b>'+name+'</b><small>'+prices[id]+'</small></span><strong>Plant '+icon("arrow")+'</strong></button>'
    ).join("")+'</div>';
}

function action(id,label,key,style="gold"){
  return '<button class="'+style+'" data-action="'+id+'">'+icon(key)+label+'</button>';
}
function when(hour) {
  const minutes=Math.floor(hour*60);
  const pad=n=>String(n).padStart(2,"0");
  return pad(Math.floor(minutes/60))+":"+pad(minutes%60);
}
function care(bed,plot,state,forecast) {
  const {kind,stage,amount,item,near}=bed;
  const rain=stage===1 || stage===3;
  const ready=stage>=3;
  const headline=ready?"In bloom":stage>0?"Bud":"Sprout";
  const reward=names[item]+" × "+amount;
  const shelter=state.creative || state.shelter===2;
  const target=forecast[stage===0?4:0];
  const snow=bed.y+1>=target.snowline;
  const weather=snow?"snow":"rain";
  const event=stage===0?(snow?"Snow":"Rain"):"Dawn";
  const pending=event+" · Day "+target.day+" · "+when(target.hour);
  const detail=stage===0?"Keep the sky open for the next shower.":(rain?"Rain":"Snow")+" · "+reward;
  const card='<div class="garden-card"><span>'+portrait(kind)+'</span><span><b>'+blooms[kind]+
    '</b><strong>'+headline+'</strong><small>'+detail+'</small></span></div>';
  const steps='<div class="stages">'+["Sprout","Bud","Bloom"].map((label,i)=>
    '<span '+(i<=(ready?2:stage>0?1:0)?'class="done"':'')+'>'+label+'</span>').join("")+'</div>';
  let buttons="";
  if (ready) {
    if (near) buttons=action("harvest","Harvest"+(state.creative?"":" · "+reward),"garden");
    else buttons='<small>Get within ten blocks to harvest.</small>';
  } else if (stage===0 && !bed.open) {
    buttons='<p>Remove the roof above the shale block so this sprout can catch a shower.</p>';
  } else if (shelter) {
    buttons=action("garden-rest","Rest until "+pending,stage===0?weather:"sun");
  } else {
    buttons='<small>'+pending+'. Rest under a lantern arch to skip ahead.</small>'+
      (plot.haven ? action("garden-haven","Travel to lantern arch","home"):
        '<button class="gold" data-action="design" data-value="0">Preview lantern arch '+icon("plans")+'</button>');
  }
  return card+steps+buttons;
}

function picker(site,beds) {
  const address=b=>b.x+" E · "+b.z+" S · Level "+b.y;
  if (beds.length===1) return '<div class="spread"><b>Garden bed</b><small>'+address(beds[0])+'</small></div>';
  return '<label class="bed-picker">Garden bed<select id="bed-site">'+beds.map(b=>
    '<option value="'+b.site+'" title="'+address(b)+'" '+(site===b.site?"selected":"")+'>'+
    (blooms[b.kind]||"Empty")+' · '+b.x+','+b.z+' · L'+b.y+'</option>').join("")+'</select></label>';
}

export function gardenPage(plot,state,times) {
  const {bed,beds,picked,receipt}=plot;
  const build='<button class="ghost" data-action="design" data-value="5">'+icon("plans")+
    (bed?"Build another bed":"Build a garden bed")+'</button>';
  if (!bed) return '<p>Grow flowers for building materials. Place a garden bed under open sky and plant a free seed.</p>'+
    record(picked)+build+'<small>A lantern arch nearby lets you rest until a shower or dawn.</small>';
  const info=receipt?'<div class="garden-receipt" role="status">'+icon("check")+receipt+'</div>':"";
  const walk=action("bed-walk","Walk to bed","pin",bed.near?"ghost":"gold");
  const tend=bed.kind>=0 ? care(bed,plot,state,times) :
    bed.near ? chooser(plot) : '<p>Get within ten blocks of the bed to plant.</p>';
  const controls=!bed.clear ? '<p>Clear two blocks above the shale center to tend this bed.</p>' :
    tend+(bed.kind>=0 || !bed.near ? walk : "");
  const count=plot.total>beds.length ? '<small>Showing all plants and the nearest '+plot.limit+' empty beds.</small>' : "";
  return info+picker(bed.site,beds)+controls+record(picked)+build+count;
}
