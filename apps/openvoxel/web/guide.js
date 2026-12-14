import { names, sites } from "./engine.js";
import { cube, icon } from "./icons.js";

// The optional guide turns the camera. Steering or looking away immediately
// gives control back to the player. All movement still goes through Rust.
const $ = id => document.getElementById(id);
const reduced = matchMedia("(prefers-reduced-motion: reduce)");
const quest = $("quest");
let point, origin, objective, resource, ready, label;
let lastCard = "";

export function stopGuidance() {
  point = null;
  $("guidance").hidden = $("take").hidden = $("approach").hidden = true;
  $("interact").hidden = false;
}

export function track(engine, state, action, toast) {
  if (point) {
    stopGuidance();
    return drawGuide(state);
  }
  objective = state.objective;
  if (objective === 0) return action("guide");
  if (objective === 3) return action("craft");
  if (objective === 5) return action("map");
  if (objective === 4 && state.near >= 0 && !(state.signals & (1 << state.near))) {
    return action("relight");
  }
  point = engine.waypoint();
  origin = state.eye;
  if (!point) return toast("No exposed deposit in sight. Try digging into the hillside.");
  resource = objective === 1 ? 10 : objective === 2 ? 6 : 0;
  label = resource ? names[resource] : sites[state.sites.findIndex(site => site[0] === point[0])];
  drawGuide(state);
}

export function steer(engine, state, input) {
  if (!point) return;
  const [dt, forward, right,, look, tilt] = input;
  if (look || tilt || right || forward < 0) return stopGuidance();
  // The beach can drop behind a lip of rock on the descent. Follow the
  // nearest exposed patch as the player walks rather than aiming through it.
  if (resource && Math.hypot(...state.eye.map((v,i) => v-origin[i])) > .23) {
    point = engine.waypoint() || point;
    origin = state.eye;
  }
  const [x,y,z] = point.map((v,i) => v-state.eye[i]);
  const yaw = Math.atan2(x,-z)-state.yaw;
  const pitch = Math.atan2(y,Math.hypot(x,z))-state.pitch;
  const turn = Math.atan2(Math.sin(yaw),Math.cos(yaw));
  const ease = reduced.matches ? 1 : 1-Math.exp(-16*dt);
  input[4] = turn*ease;
  input[5] = pitch*ease;
  if (Math.abs(turn) > .28 || ready) input[1] = 0;
}

export function drawGuide(state) {
  const arrived = state.near >= 0 && !(state.signals & (1 << state.near));
  if (point && (state.objective !== objective || state.event === 1 || state.event === 2 ||
      state.event === 6 || (objective === 4 && arrived))) {
    stopGuidance();
  }
  updateCard(state, arrived);
  if (!point) return;
  const delta = point.map((v,i) => v-state.eye[i]);
  const distance = Math.ceil(Math.hypot(...delta));
  ready = !!resource && state.target === resource && (state.grounded || state.swimming);
  $("guidance").hidden = false;
  $("interact").hidden = true;
  $("take").hidden = !ready;
  $("approach").hidden = ready;
  const caption = ready ? label : label + " · " + distance + " blocks";
  if ($("destination").textContent !== caption) $("destination").textContent = caption;
  const keys = ready ? "Hold Q to gather" : "Hold W to walk";
  if ($("guide-key").textContent !== keys) $("guide-key").textContent = keys;
}

function updateCard(state, arrived) {
  const key = [state.objective,state.items[10],state.items[6],state.signals,arrived,!!point].join();
  if (key === lastCard) return;
  lastCard = key;
  const button = point ? "Stop" : "Find";
  const marks = state.sites.map((_,i) => state.signals & (1 << i) ? "◆" : "◇").join("");
  const [illustration, title, hint] = [
    ["<span>"+marks+"</span>", "Free build", "Guide"],
    [cube(10), "Amber " + state.items[10] + "/2", button],
    [cube(6), "Sand " + state.items[6] + "/2", button],
    [cube(21), "Sun lens", "Make"],
    [icon("tower"), "Towers " + (marks.split("◆").length-1) + "/3", arrived ? "Light" : button],
    ["<span>"+marks+"</span>", "All lit", "Map"]
  ][state.objective];
  quest.innerHTML = illustration + title + '<strong><kbd>G</kbd>' + hint + '</strong>';
}
