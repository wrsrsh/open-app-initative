import { names, sites } from "./engine.js";
import { icon } from "./icons.js";
import { outlook } from "./forecast.js";
import { beltHTML } from "./journal.js";

const $ = id => document.getElementById(id);
const compass = $("dial");
const headings = ["N","NE","E","SE","S","SW","W","NW"];
const ticks = [];
for (let i = 0; i < 40; i++) {
  const marker = document.createElement("span");
  marker.textContent = i%5 === 0 ? headings[i/5] : "·";
  if (i%5) marker.className = "tick";
  compass.append(marker);
  ticks.push(marker);
}
const signals = sites.map(site => {
  const marker = document.createElement("span");
  marker.title = site;
  marker.className = "beacon";
  compass.append(marker);
  return marker;
});

const direction = document.createElement("span");
direction.className = "bearing";
direction.innerHTML = icon("pin");
compass.append(direction);

function pointTo(pin,state) {
  $("tracker").hidden = direction.hidden = !pin;
  if (!pin) return;
  const dx=pin.x+.5-state.eye[0], dz=pin.z+.5-state.eye[2], dy=pin.y+1.6-state.eye[1];
  const distance = Math.hypot(dx,dy,dz);
  const angle = Math.atan2(dx,-dz)-state.yaw;
  const signed = Math.atan2(Math.sin(angle),Math.cos(angle));
  const offset = Math.max(-36,Math.min(36,signed/Math.PI*145));
  direction.style.left = offset.toFixed(2)+"%";
  direction.hidden = distance<.9;
  setText("pin-title",pin.name);
  $("tracker").title = pin.name+" · "+Math.ceil(distance)+" blocks · Map pins (J)";
  const arrow = Math.abs(offset)<36 ? "" : signed>0 ? "› " : "‹ ";
  setText("pin-distance",distance<.9 ? "Here" : arrow+Math.ceil(distance));
}

function dial(node, angle) {
  const offset = Math.atan2(Math.sin(angle),Math.cos(angle)) / Math.PI * 145;
  node.hidden = Math.abs(offset) > 54;
  if (!node.hidden) node.style.left = offset.toFixed(2) + "%";
}

function setText(id, text) {
  const node = $(id);
  if (node.textContent !== text) node.textContent = text;
}

const cached = {};
function setHTML(id, html) {
  if (cached[id] !== html) {
    $(id).innerHTML = html;
    cached[id] = html;
  }
}

let lastBelt = "";
export function updateHud(state, name, belt) {
  const minutes = Math.floor(state.hour * 60);
  const time = String(Math.floor(minutes/60)).padStart(2,"0") + ":" + String(minutes%60).padStart(2,"0");
  setHTML("clockicon",icon(outlook(state,state.eye[1])[0]));
  setText("clock", "Day " + state.day + " · " + time + (state.flying ? " · Flying" : ""));
  setText("location", state.near < 0 ? name : sites[state.near]);
  ticks.forEach((node,i) => dial(node,i*Math.PI/20-state.yaw));
  state.sites.forEach(([x,,z],i) => {
    const node = signals[i];
    const mark = state.signals & (1 << i) ? "◆" : "◇";
    if (node.textContent !== mark) node.textContent = mark;
    dial(node, Math.atan2(x-state.eye[0],state.eye[2]-z)-state.yaw);
  });
  pointTo(state.tracked,state);
  const beltState = [state.selected,state.revision,state.creative,...belt,...state.items].join(",");
  if (lastBelt !== beltState) {
    $("belt").innerHTML = beltHTML(state,belt);
    lastBelt = beltState;
  }
  $("gather").style.strokeDashoffset = 1-state.progress;
  const nearby = state.near >= 0 && !(state.signals & (1 << state.near));
  const ready = state.items[21] || state.creative;
  setHTML("interact", nearby ? '<button data-action="' + (ready ? "relight" : "craft") +
    '">' + (ready ? "Set sun lens" : "Craft sun lens") + '</button>' :
    state.shelter === 2 && !state.progress ?
      '<button data-action="weather">' + icon("moon") + 'Rest by lantern</button>' : "");
  setText("inspect", state.target ? names[state.target] + " · " + (state.target >= 16 ? "Protected" : "Gather") : names[state.selected]);
  $("fly").hidden = !state.creative;
}

let timer = 0;
export function toast(text, duration = 2600) {
  clearTimeout(timer);
  if ($("book").open) {
    $("warning").textContent = text;
    return;
  }
  setText("toast",text);
  $("toast").classList.add("shown");
  timer = setTimeout(() => $("toast").classList.remove("shown"),duration);
}

export function tell(state, sounds) {
  const id = state.event;
  if (!id) return;
  sounds.cue(id,state.material);
  const line = [
    "", state.creative ? "" : "+1 " + names[state.material], "",
    "Made " + names[state.material],
    [1,2,4].includes(state.signals) ? "Tower lit · cabin plan unlocked" : "Tower lit · travel unlocked",
    "Observatory unlocked. Look north at night for the aurora.", "Arrived at " + (sites[state.near] || "camp"),
    "Rested six hours", "Move closer", "Choose an open space", "No blocks left · open the satchel",
    "Part of an old foundation", "Satchel full", "Craft a sun lens at the workshop",
    "Gather the missing materials", "Light this tower to unlock travel", "Arrived at your haven",
    "Day " + state.day + " · " + outlook(state,state.eye[1])[1]
  ][id];
  if (line) toast(line,id === 1 ? 900 : id === 5 ? 6000 : 2600);
}
