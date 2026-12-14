import { icon } from "./icons.js";

const names = ["Sunrise","Noon","Sunset","Night"];
const pad = n => String(Math.floor(n)).padStart(2,"0");
const clock = hour => pad(hour) + ":" + pad((hour*60)%60);

export function outlook(sky,y) {
  if (sky.rain>.05) return y >= sky.snowline ? ["snow","Snow"] : ["rain","Rain"];
  if (sky.clouds>.22) return ["cloud","Cloudy"];
  return sky.hour>=6 && sky.hour<18 ? ["sun","Sunny"] : ["moon","Clear night"];
}

function vista(sky,lit,night) {
  const colors = night ? ["#1b2746","#6177a0","#364869","#183643"] :
    sky==="sun" ? ["#65aaea","#ffe0a3","#679c9b","#426f68"] :
    ["#5c7484","#c1d6dc","#738e95","#426672"];
  const [top,low,mountain,ground] = colors;
  const light = lit ? "#ffd275" : "#44616a";
  const cap = sky==="snow" ? "#fff9e7" : "#d97747";
  const orb = sky==="sun" ? '<circle cx="98" cy="24" r="14" fill="#fff6c0"/>' :
    sky==="moon" ? '<path d="M102 12a12 12 0 1 0 11 17q-16 0-11-17" fill="#fff1bc"/>' :
    '<path fill="#d7e3e8" opacity=".72" d="M60 23h11v-6h14v-5h14v6h15v8H60zm49 13h17v-7h15v4h12v7h-44Z"/>';
  let weather="";
  if (sky==="rain" || sky==="snow") {
    for(let i=0;i<34;i++){
      const x=(i*37+20)%151, y=(i*i*47+13*i+6)%83;
      weather+='<path fill="#f5fbff" opacity=".72" d="M'+x+' '+y+
        (sky==="rain"?'l-2 7h1l2-7Z':'h2v2h-2Z')+'"/>';
    }
  }
  return '<svg viewBox="0 0 152 88" aria-hidden="true">' +
    '<defs><linearGradient id="forecast-sky" x2="0" y2="1"><stop stop-color="'+top+'"/>' +
    '<stop offset="1" stop-color="'+low+'"/></linearGradient></defs>' +
    '<rect width="152" height="88" fill="url(#forecast-sky)"/>'+orb+
    '<path fill="'+mountain+'" d="M0 50h12v-9h13v-7h12v8h8v6h12v8h18v-4h23v-5h19v-5h16v4h8v5h11v37H0Z"/>'+
    '<path fill="'+ground+'" d="M0 57h15v4h16v4h16v5h53v-3h25v-8h27v29H0Z"/>'+
    '<path fill="#1b4243" d="M27 68V54h-9v-8h5v-9h4v-9h6v9h4v9h4v8h-9v14ZM127 71V59h-9v-8h5v-8h4v-9h6v9h4v8h4v8h-8v12Z"/>'+
    '<path fill="#653932" d="M57 51h50v22H57ZM95 33h6v16h-6Z"/>'+
    '<path fill="#956447" d="M57 51h31v22H57Z"/>'+
    '<path fill="'+cap+'" d="M52 54v-6h5v-6h7v-6h32v6h7v6h7v6Z"/>'+
    '<path fill="#4d332f" d="M68 56h10v17H68Z"/>'+
    '<path fill="'+light+'" d="M70 58h6v7h-6Zm22-1h5v6h-5Zm7 0h5v6h-5ZM46 70h6v7h-6Z"/>'+
    '<path fill="'+cap+'" d="M49 74h71v3H49Z" opacity=".76"/>'+weather+'</svg>';
}

export function forecast(state,times) {
  const y = state.eye[1], [key,description]=outlook(state,y);
  const warm=state.shelter===2, canRest=state.creative || warm;
  const status=["Out in the open","Under cover","Lantern shelter"][state.shelter];
  const help = warm ? "Choose when to wake." : state.creative ? "In free build you can rest anywhere." :
    "Stand beneath a lantern arch to choose a time. A three-block roof and a visible lantern work too.";
  const choices=times.slice().sort((a,b)=>a.day-b.day||a.hour-b.hour).map(time=>{
    const [key,weather]=outlook(time,y);
    const when=names[time.id] || (key==="snow" ? "Snowfall" : "Rainfall");
    return '<button class="watch ghost" data-action="wake" data-value="'+time.id+'" '+
      (canRest ? "" : "disabled")+'><span>'+icon(key)+'</span>'+
      '<span><b>'+when+'</b><small>'+weather+' · Day '+time.day+'</small></span>'+
      '<time>'+clock(time.hour)+'</time>'+icon(canRest ? "arrow" : "lock")+'</button>';
  });
  return '<div class="weather-banner"><div><small>Day '+state.day+' · '+clock(state.hour)+
    '</small><b>'+description+'</b><small>'+status+'</small></div>'+
    vista(key,warm,state.hour<6||state.hour>=18)+'</div>'+
    '<p>'+help+'</p><div class="stack watches">'+choices.join("")+'</div>'+
    (canRest ? "" : '<button class="gold" data-action="plans">Open plans '+icon("plans")+'</button>')+
    '<small>Forecast for this elevation. Higher ridges can receive snow when rain falls by the lake.</small>';
}
