import { wildlifePage } from "./wildlife.js";
import { gardenPage } from "./garden.js";
import { drawPins, pinPage } from "./atlas.js";
import { colors, names, sites, recipes } from "./engine.js";
import { cube, icon } from "./icons.js";
import { forecast, outlook } from "./forecast.js";
import { planCards } from "./plans.js";

const escape = value => String(value).replace(/[&<>"']/g, c => ({
  "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;"
})[c]);
const grids = [1,2,3,4,5,6,7,8,9,10,11,12,13,14,15];

export function beltHTML(state, belt) {
  return belt.map((type, index) => {
    const amount = state.creative ? "∞" : state.items[type];
    const selected = state.selected === type;
    return '<button class="slot ' + (selected ? "selected " : "") + (amount ? "" : "empty") +
      '" data-action="slot" data-value="' + index + '" title="' + names[type] + '" aria-label="' +
      names[type] + ', ' + amount + '" aria-pressed="' + selected + '"><em>' + (index + 1) +
      '</em>' + cube(type) + '<b>' + amount + '</b></button>';
  }).join("");
}

function bag(state, belt) {
  const items = grids.map(type => {
    const active = state.selected === type;
    return '<button class="item ' + (active ? "selected" : "") + '" data-action="equip" data-value="' + type +
      '" aria-pressed="' + active + '">' + cube(type) + names[type] +
      '<b>' + (state.creative ? "∞" : state.items[type]) + '</b></button>';
  });
  return '<div class="spread"><p>Choose a slot, then a material.</p><strong>' + state.built + ' built</strong></div>' +
    '<div class="belt">' + beltHTML(state,belt) + '</div>' +
    '<div class="grid">' + items.join("") + '</div>';
}

function craft(state) {
  if (state.creative) {
    return '<p>You have unlimited materials and lenses in free build. Choose a block from your satchel or step into a tower to light it.</p>' +
      '<button class="gold" data-action="bag">Choose materials ' + icon("bag") + '</button>';
  }
  return '<div class="spread"><p>Combine your gathered materials.</p><strong>Sun lenses · ' +
    state.items[21] + '</strong></div><div class="stack">' +
    recipes.map(([type, count, costs], index) => {
      const canMake = costs.every(([t,n]) => state.items[t] >= n) && state.items[type] + count <= 999;
      const materials = costs.map(([t,n]) => names[t] + ' ' + state.items[t] + '/' + n).join(' · ');
      return '<div class="row">' + cube(type) + '<div class="copy"><b>' + names[type] +
        (count > 1 ? ' × ' + count : '') + '</b><small>' + materials + '</small></div>' +
        '<button class="gold" data-action="make" data-value="' + index + '" aria-label="Make ' +
        names[type] + '" ' + (canMake ? "" : "disabled") + '>Make</button></div>';
    }).join("") + '</div><small>Each recipe shows what you have and what it costs.</small>';
}

function map(state, havens) {
  const doors = havens.map(({key,x,y,z}) =>
    '<button class="ghost" data-action="haven" data-value="'+key+'">'+icon("home")+
    'Haven · '+Math.floor(x)+' E · '+Math.floor(z)+' S · Floor '+(Math.floor(y)-3)+'</button>'
  ).join("");
  const villages = doors ? '<div class="stack havens"><h3>Lantern arches</h3>'+doors+
    '<small>Keep the two blocks below each lantern clear for travel.</small></div>' : "";
  const markers = sites.map((site, i) => {
    const lit = !!(state.signals & (1 << i));
    return '<button class="ghost" data-action="travel" data-value="' + (i+1) + '" ' +
      (lit ? "" : "disabled") + '>' + icon(lit ? "check" : "tower") + (i+1) + ' · ' + site + '</button>';
  });
  return '<div class="columns terrain"><canvas id="map" width="432" height="432" tabindex="0" aria-label="Valley survey, north up. Pick a spot to add a pin."></canvas>' +
    '<div class="paths"><button class="ghost" data-action="travel" data-value="0">' + icon("home") +
    'Camp</button>' + markers.join("") + '</div></div><p>' +
    (state.signals === 7 ? 'Look north from the jetty after dusk to see the aurora.' :
      'Restored towers become travel stops. The amber arrow shows your position.') + '</p>' +
    '<div class="spread"><small>Seed ' + state.seed + ' · ' + Math.floor(state.eye[0]) + ' east · ' +
    Math.floor(state.eye[2]) + ' south</small><button class="ghost" data-action="rest">' +
    icon("sun") + 'Rest 6 hours</button></div>' +
    '<div class="columns"><button class="ghost" data-action="pins">' + icon("pin") +
    'Map pins</button><button class="ghost" data-action="weather">' + icon(outlook(state,state.eye[1])[0]) +
    'Forecast</button></div><div class="columns">' + wildlifeButton(state) +
    '<button class="ghost" data-action="garden">'+icon("garden")+'Garden</button></div>' + villages;
}

export function paintMap(state, survey, mapCanvas, havens, chart) {
  const ctx = mapCanvas.getContext("2d");
  const pixel = 3;
  for (let i = 0; i < 144 * 144; i++) {
    const h = survey[i*2+1];
    const other = i >= 144 ? survey[(i-144)*2+1] : h;
    const type = survey[i*2];
    ctx.globalAlpha = 1;
    ctx.fillStyle = colors[type] || "#493b34";
    const x = i%144 * pixel, y = Math.floor(i/144)*pixel;
    ctx.fillRect(x,y,pixel,pixel);
    ctx.fillStyle = h < other ? "#152421" : "#fff1cf";
    ctx.globalAlpha = Math.min(.35, Math.abs(h-other)*.13);
    ctx.fillRect(x,y,pixel,pixel);
  }
  ctx.globalAlpha = 1;
  ctx.font = "bold 20px system-ui";
  ctx.textAlign = "center";
  for (const [i,p] of [...state.sites, [72.5,18,112.5]].entries()) {
    const x = p[0]*pixel, y = p[2]*pixel;
    ctx.fillStyle = "#142a24";
    ctx.strokeStyle = i === 3 || state.signals & (1 << i) ? "#ffdc79" : "#f8f7de";
    ctx.lineWidth = 2;
    ctx.beginPath();
    ctx.arc(x,y,15,0,Math.PI*2);
    ctx.fill(); ctx.stroke();
    ctx.fillStyle = ctx.strokeStyle;
    ctx.fillText(i===3 ? "⌂" : i+1,x,y+7);
  }
  for (const haven of havens) {
    const x = haven.x*pixel, y = haven.z*pixel;
    ctx.fillStyle = "#083535";
    ctx.fillRect(x-9,y-9,18,18);
    ctx.fillStyle = "#79fbca";
    ctx.fillRect(x-7,y-7,14,14);
  }
  drawPins(ctx,chart);
  ctx.translate(state.eye[0]*pixel,state.eye[2]*pixel);
  ctx.rotate(state.yaw);
  ctx.fillStyle = "#ffcf61"; ctx.strokeStyle = "#2b261b"; ctx.lineWidth = 3;
  ctx.beginPath();ctx.moveTo(0,-17);ctx.lineTo(-10,10);
  ctx.lineTo(0,6);ctx.lineTo(10,10);ctx.closePath();
  ctx.stroke();ctx.fill();
}

function guide(touch) {
  const entries = touch ? [
    ["Track objective","Tap Find"],["Walk or pause","Tap Walk / Pause"],["Move", "Left stick"],["Look","Swipe"],["Gather","Hold hand"],["Place","Cube"],
    ["Swim or fly","↑ / ↓"],["Journal","Bag"]
  ] : [
    ["Track objective","G"],["Walk or pause","Y"],["Move","W A S D"],["Sprint","Shift"],["Jump / rise","Space"],["Dive / lower","X"],
    ["Gather","Left click / Q"],["Place","Right click / V"],["Select","1 – 7 / wheel"],
    ["Look","Mouse / arrows"],["Satchel","B"],["Workshop","C"],["Plans","N"],["Map","M"],
    ["Map pins","J"],["Forecast","T"],["Wildlife","L"],["Garden","U"],["Light tower","E"],["Return to camp","R"],["Free flight","F"],["Hide interface","P"],["Pause","Esc"]
  ];
  const start = touch ? "Tap Find on your objective" : "Press G";
  return '<ol class="notes"><li>' + start + ' to face the next resource or tower. Look around to stop following it.</li>' +
    '<li>'+(touch?"Tap Walk":"Press Y")+' to follow one trail. Pause anywhere, or hold forward to walk at your own pace. You stop at the destination.</li>' +
    '<li>Gather <strong>amber</strong> from the gold-flecked rocks by the jetty and <strong>sand</strong> at the water’s edge.</li>' +
    '<li>Make a sun lens in the workshop. Follow a diamond on the compass to a tower and set the lens in its cradle.</li>' +
    '<li>Open Plans in the journal to build a lantern arch. Keep the doorway clear and your map will show it as a travel stop.</li>' +
    '<li>Pick a place on the map to save a pin. Follow the bright trail by holding forward, or use its compass marker.</li>' +
    '<li>Open Wildlife on the map to find a lookout. Frame the animal and choose Log. A first sighting unlocks return visits.</li>' +
    '<li>Stand under a lantern arch to rest until dawn, dusk or the next shower. Open Forecast from the map to see the weather.</li>' +
    '<li>Build a garden bed from Plans and choose a seed. Rain or snow forms a bud. Harvest after dawn from Garden on the map.</li>' +
    '<li>Light one tower for the cabin plan and all three for the observatory. Free build includes every plan, unlimited materials and flight.</li></ol>' +
    '<details class="pad-guide" '+(document.body.hasAttribute("data-pad")?"open":"")+'><summary>Standard controller</summary>'+
    '<p>Move with the left stick and look with the right. Press the left stick while moving to sprint. On a trail, press it at rest to walk or pause. A rises and B descends. X follows an objective. Y opens the satchel.</p>'+
    '<p>The right trigger gathers and the left places. The shoulders change slots or journal tabs. On the direction pad, up opens Plans, down opens Forecast, right opens the map and left opens pins.</p>'+
    '<p>Use Menu to pause. In a menu, A chooses and B returns. In Plans, move with the direction pad, rotate with X and press A to build. Y undoes the build.</p></details>'+
    '<div class="keylist">' + entries.map(([action,key]) => '<div><span>' + action + '</span><kbd>' + key + '</kbd></div>').join("") + '</div>';
}

function wildlifeButton(state) {
  const count=state.observed.toString(2).replaceAll("0","").length;
  return '<button class="ghost" data-action="wildlife">'+icon("wildlife")+'Wildlife · '+count+' / 4</button>';
}

function pause(name, state, saved) {
  return '<div class="spread"><div><h3>' + escape(name) + '</h3><small>' +
    (state.creative ? "Free build" : "Expedition") + ' · Day ' + state.day +
    '</small></div><small>' + (saved ? 'Saved on this device' : 'Save unavailable') +
    '</small></div><button class="gold" data-action="close">Resume ' + icon("arrow") + '</button>' +
    '<div class="columns"><button class="ghost" data-action="bag">' + icon("bag") + 'Journal</button>' +
    '<button class="ghost" data-action="settings">' + icon("settings") + 'Settings</button>' +
    '<button class="ghost" data-action="export">' + icon("download") + 'Save file</button>' +
    '<button class="ghost" data-action="travel" data-value="0">' + icon("home") + 'Camp</button></div>' +
    '<div class="columns"><button class="ghost" data-action="camera">' + icon("camera") + 'Field camera</button>' +
    '<button class="ghost" data-action="weather">' + icon(outlook(state,state.eye[1])[0]) + 'Forecast</button></div>' +
    wildlifeButton(state) + '<button class="ghost" data-action="title">Return to title</button>';
}

function settings(options) {
  return '<label>Scenery<select id="quality">' +
    ["Fast · simple water", "Balanced · shadows", "Full · reflections", "Auto · adapt to speed"].map((label,i) =>
      '<option value="' + i + '" ' + (i === options.quality ? "selected" : "") + '>' + label + '</option>'
    ).join("") + '</select></label>' +
    '<label>Look sensitivity<input type="range" id="sensitivity" min="0.3" max="2.5" step="0.1" value="' +
    options.sensitivity + '"></label><label>Field of view<input type="range" id="fov" min="55" max="95" value="' +
    options.fov + '"></label><label class="spread">Sound<input type="checkbox" id="audio" ' + (options.audio ? 'checked' : '') +
    '></label><label class="spread">Touch controls<input type="checkbox" id="touchEnabled" ' +
    (options.touchEnabled ? 'checked' : '') + '></label>' +
    '<label class="spread">High contrast controls<input id="contrast" type="checkbox" '+(options.contrast?"checked":"")+'></label>'+
    '<label class="spread">Gather with one tap<input id="tapGather" type="checkbox" '+(options.tapGather?"checked":"")+'></label>'+
    '<small>One tap gathers the block in your sights. Tap again or look away to cancel.</small>'+
    '<button class="gold" data-action="close">Done</button>';
}

function worlds(slots) {
  return '<div class="stack">' + slots.map((slot,i) => {
    if (!slot) return '<button class="row" data-action="new" data-value="' + i + '"><span>Create world ' +
      (i+1) + '</span>' + icon("plus") + '</button>';
    return '<div class="row"><div class="copy"><b>' + escape(slot.name) +
      '</b><small>' + (slot.creative ? "Free build" : "Expedition") + ' · Day ' + escape(slot.day) +
      '</small></div><button class="ghost" data-action="new" data-value="' + i +
      '">Replace</button><button class="gold" data-action="open" data-value="' + i + '">Open</button></div>';
  }).join("") + '</div><p>Each world saves in this browser. Use Save file from the pause menu to keep a backup.</p>';
}

function newWorld(slot) {
  const seed = crypto.getRandomValues(new Uint32Array(1))[0];
  return '<form id="create"><label>World name<input name="name" type="text" maxlength="28" value="Juniper Lake" required></label>' +
    '<label>Mode<select name="mode"><option>Expedition</option><option>Free build</option></select></label>' +
    '<label>Terrain seed<input type="number" name="seed" min="0" max="4294967295" step="1" required value="' +
    seed + '"></label>' + (slot ? '<label class="spread"><span class="warning">Replace ' + escape(slot.name) +
      ' and its saved changes</span><input type="checkbox" name="replace" required></label>' : '') +
    '<button class="gold" type="submit">Create world ' + icon("arrow") + '</button>' +
    '<button class="ghost" data-action="import" type="button">' + icon("upload") + 'Load a .dusk file</button></form>';
}

export function journal(page, { options, state, name, belt, slots, slot, saved, playing, catalogue, havens, times, chart, animals, plot }) {
  const book = document.getElementById("book");
  const nav = ["bag","craft","plans","map","guide"];
  const isJournal = playing && nav.includes(page);
  const labels = {
    garden: "Weather garden", wildlife: "Wildlife", pins: "Map pins", weather: "Forecast", pause: "Paused", settings: "Settings", bag: "Satchel", craft: "Workshop", plans: "Plans", map: "Map", guide: "Guide",
    worlds: "Your worlds", new: slots[slot] ? "Replace world" : "New world"
  };
  document.getElementById("heading").textContent = isJournal ? "Field journal" : labels[page];
  book.classList.toggle("garden",page==="garden");
  book.classList.toggle("outlook",page==="weather");
  book.classList.toggle("atlas",page==="pins");
  book.classList.toggle("narrow", !isJournal && page !== "guide" && page !== "pins");
  document.getElementById("tabs").innerHTML = isJournal ? nav.map(tab =>
    '<button data-action="' + tab + '" class="' + (page === tab ? "active" : "") +
    '" aria-pressed="' + (page === tab) + '">' + icon(tab) + labels[tab] + '</button>').join("") : "";
  const views = {
    bag: () => bag(state,belt), craft: () => craft(state), plans: () => planCards(catalogue,state),
    wildlife: () => wildlifePage(animals),
    garden: () => gardenPage(plot,state,times),
    pins: () => pinPage(chart,escape), map: () => map(state,havens), weather: () => forecast(state,times),
    guide: () => guide(options.touchEnabled), pause: () => pause(name,state,saved),
    settings: () => settings(options), worlds: () => worlds(slots), new: () => newWorld(slots[slot])
  };
  document.getElementById("page").innerHTML = views[page]() + '<div id="warning" role="status"></div>';
  if (!book.open) book.showModal();
}
