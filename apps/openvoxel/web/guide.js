import { names, sites } from "./engine.js";
import { cube, icon } from "./icons.js";

// The optional guide turns the camera. Steering or looking away immediately
// gives control back to the player. All movement still goes through Rust.
const $ = id => document.getElementById(id);
const reduced = matchMedia("(prefers-reduced-motion: reduce)");
const quest = $("quest");
let point, objective, resource, ready, label, animal, bed;
let lastCard = "", pin = false, reached = false;
let walking = false;

function caption(id, text) {
  if ($(id).textContent !== text) $(id).textContent = text;
}

export function stopGuidance() {
  point = null;
  walking = false;
  $("stride").hidden = true;
  animal = bed = null;
  $("trail-camera").hidden = $("trail-bed").hidden = true;
  $("guidance").classList.remove("flower");
  pin = reached = false;
  $("guidance").hidden = $("take").hidden = $("approach").hidden = true;
  $("interact").hidden = false;
}

export function track(engine, state, action, toast) {
  if (animal != null && reached) return action("wild-camera",animal);
  if (bed != null && reached) return action("bed-open",bed);
  if (point) {
    stopGuidance();
    return drawGuide(state);
  }
  objective = state.objective;
  if (objective === 0) return action("plans");
  if (objective === 3) return action("craft");
  if (objective === 5) return action("map");
  if (objective === 4 && state.near >= 0 && !(state.signals & (1 << state.near))) {
    return action("relight");
  }
  point = engine.waypoint();
  if (!point) return toast("Trail blocked. Return to camp on the map or dig a way through.",4800);
  resource = objective === 1 ? 10 : objective === 2 ? 6 : 0;
  label = resource ? names[resource] : sites[state.sites.findIndex(site => site[0] === point[0])];
  drawGuide(engine.state());
}

export function followPin(state, place) {
  point = [place.x+.5,place.y+1.6,place.z+.5];
  label = place.name;
  resource = 0;
  objective = state.objective;
  pin = true;
  reached = false;
  drawGuide({...state, atTrailEnd:false});
}

export function followGarden(state, locus, name) {
  point=[locus.x+.5,locus.y+1.7,locus.z+.5];
  bed=locus.site;
  label=name;
  objective=state.objective;
  resource=0;
  pin=reached=false;
  drawGuide({...state,atTrailEnd:false});
}

export function followAnimal(state, spot, name) {
  point = spot.center;
  animal = spot.id;
  label = name;
  objective = state.objective;
  resource = 0;
  pin = reached = false;
  drawGuide({...state,atTrailEnd:false});
}

export function steer(input) {
  if (!point) return;
  const [, forward, right,, look, tilt] = input;
  if (look || tilt || right || forward < 0 || (pin && reached && !forward)) return stopGuidance();
  input[3] |= 16 | (reduced.matches ? 32 : 0);
}

export function drawGuide(state, notify) {
  const arrived = state.near >= 0 && !(state.signals & (1 << state.near)) &&
    (!point || (state.atTrailEnd && state.target === 18));
  const special=animal!=null || bed!=null;
  if (point && walking) {
    if (state.walk === 2) notify?.("Trail blocked. Stop and choose a new route.",4200);
    else if (state.atTrailEnd && pin) notify?.("Arrived · "+label);
    else if (state.atTrailEnd && objective === 4 && !special) notify?.("Choose Light to set your sun lens.");
  }
  if (point && (state.objective !== objective || state.event === 1 || state.event === 2 ||
      state.event === 6 || (pin || special ? state.flying : objective === 4 && arrived))) {
    stopGuidance();
  }
  reached = (pin || special) && state.atTrailEnd;
  updateCard(state, arrived);
  if (!point) return;
  const photo = reached && animal != null;
  const tending = reached && bed != null;
  const pad = document.body.hasAttribute("data-pad");
  const left = state.trailLength-state.trailStep;
  walking = state.walk === 1;
  ready = state.atTrailEnd && !!resource && state.target === resource && (state.grounded || state.swimming);
  $("guidance").hidden = false;
  $("interact").hidden = true;
  $("take").hidden = !ready;
  $("approach").hidden = ready || photo || tending || walking;
  $("stride").hidden = !left;
  $("trail-bed").hidden = !tending;
  $("guidance").classList.toggle("flower",tending);
  $("guidance").classList.toggle("route",!!left);
  $("trail-camera").hidden = !photo;
  caption("destination",reached && !special ? "Arrived · "+label : label);
  caption("walk-caption",reached ? "Release" : "Hold");
  caption("steps-left",left ? left+(left===1?" step left":" steps left") : "");

  const meter = $("trail-progress");
  meter.hidden = !left;
  if (left) {
    // The route starts with our current cell. Reaching its center
    // establishes the starting line, even on a one-step approach.
    const done = Math.max(0,state.trailStep-1);
    const total = done+left;
    if (meter.getAttribute("aria-valuemax") !== String(total) ||
        meter.getAttribute("aria-valuenow") !== String(done)) {
      meter.setAttribute("aria-valuemax",total);
      meter.setAttribute("aria-valuenow",done);
      meter.firstElementChild.style.transform = "scaleX(" + done/total + ")";
    }
    const title = walking ? "Pause walk" : state.walk === 2 ? "Retry" : "Walk";
    const stride = $("stride");
    const text = (pad ? "L3 · " : "")+title;
    if (stride.textContent !== text) {
      stride.innerHTML = (pad ? "" : icon(walking?"pause":"arrow"))+text;
      stride.setAttribute("aria-label",title);
    }
  }
  const gather = document.body.classList.contains("tap-gather") ? "Tap " : "Hold ";
  const toggle = pad ? "L3" : "Y";
  const keys = tending ? (pad?"X · Tend garden":"G · Tend garden") : photo ? (pad?"X · Field camera":"G · Field camera") : reached ? (pad?"Release stick":"Release W") :
    ready ? gather+(pad?"RT":"Q")+" to gather" : walking ? toggle+" · Pause walk" :
    pad ? "L3 · Walk or push forward" : "Y · Walk or hold W";
  caption("guide-key",keys);
}

function updateCard(state, arrived) {
  const shortcut = document.body.hasAttribute("data-pad") ? "X" : "G";
  const key = [shortcut,state.objective,state.items[10],state.items[6],state.signals,arrived,!!point,pin,animal,bed,reached].join();
  if (key === lastCard) return;
  lastCard = key;
  if (bed != null) {
    quest.innerHTML = icon("garden")+'Garden<strong><kbd>'+shortcut+'</kbd>'+(reached?"Tend":"Stop")+'</strong>';
    return;
  }
  if (animal != null) {
    quest.innerHTML = icon("camera")+'Wildlife<strong><kbd>'+shortcut+'</kbd>'+(reached?"Frame":"Stop")+'</strong>';
    return;
  }
  if (pin) {
    quest.innerHTML = icon("pin")+'Following<strong><kbd>'+shortcut+'</kbd>Stop</strong>';
    return;
  }
  const button = point ? "Stop" : "Find";
  const marks = state.sites.map((_,i) => state.signals & (1 << i) ? "◆" : "◇").join("");
  const [illustration, title, hint] = [
    ["<span>"+marks+"</span>", "Free build", "Plans"],
    [cube(10), "Amber " + state.items[10] + "/2", button],
    [cube(6), "Sand " + state.items[6] + "/2", button],
    [cube(21), "Sun lens", "Make"],
    [icon("tower"), "Towers " + (marks.split("◆").length-1) + "/3", arrived ? "Light" : button],
    ["<span>"+marks+"</span>", "All lit", "Map"]
  ][state.objective];
  quest.innerHTML = illustration + title + '<strong><kbd>'+shortcut+'</kbd>' + hint + '</strong>';
}
