import { createEngine, names } from "./engine.js";
import { blooms, gardenErrors } from "./garden.js";
import { inspectSite, pickSite } from "./atlas.js";
import { renderView } from "./view.js";
import { fieldCamera } from "./camera.js";
import { species } from "./wildlife.js";
import { createPlanner, patterns } from "./plans.js";
import { drawingBench } from "./bench.js";
import { icon } from "./icons.js";
import { frameBudget } from "./quality.js";
import { preferences, worlds, write, pack, unpack, download, soundscape } from "./device.js";
import { journal, paintMap } from "./journal.js";
import { updateHud, tell, toast } from "./hud.js";
import { bindControls } from "./controls.js";
import { drawGuide, followAnimal, followGarden, followPin, steer, stopGuidance, track } from "./guide.js";

const $ = name => document.getElementById(name);
const canvas = $("valley"), book = $("book");
const options = preferences();
const budget = frameBudget();
const slots = worlds();
const sounds = soundscape();
const measure = new URL(location.href).searchParams.has("metrics");
let engine, render, controls, state, belt, studio, catalogue, planner, bench;
let pins = {entries:[]}, chart;
let plot, gardenSite, planningFromGarden=false;
let slot = -1, name = "Briarwater", playing = false, page = "", saved = false, photo = false;
let lastSave = 0, lastFrame = 0, lastPaint = 0, flash = 0, time = 0, cameraY = 0, running = true;
let repaint = true;
const active = () => playing && !page;

function latest() {
  let best = -1;
  for (let i = 0; i < slots.length; i++) {
    if (slots[i] && (best === -1 || slots[i].updated > slots[best].updated)) best = i;
  }
  return best;
}

function refreshOptions() {
  document.body.classList.toggle("touch",options.touchEnabled);
  document.body.classList.toggle("contrast",options.contrast);
  document.body.classList.toggle("tap-gather",options.tapGather);
  $("take-caption").textContent = options.tapGather ? "Tap to gather" : "Hold to gather";
  for (const b of document.querySelectorAll('[data-action="sound"]')) {
    b.innerHTML = icon(options.audio ? "sound" : "muted");
    b.setAttribute("aria-pressed",String(options.audio));
  }
  repaint = true;
}

function persist() {
  if (!playing || slot < 0) return;
  const record = pack(engine,state,name);
  slots[slot] = record;
  const wasSaved = saved;
  saved = write("save" + slot,record);
  if (!saved && (wasSaved || !lastSave)) toast("Storage unavailable. Use Save file in the pause menu.",6500);
  lastSave = performance.now();
}

function sync() {
  state = engine.state();
  state.tracked = pins.tracked;
  belt = state.belt;
  tell(state,sounds);
  if (state.event === 4 || state.event === 5) flash = .35;
  if (playing) {
    updateHud(state,name,belt);
    drawGuide(state,toast);
  }
  repaint = true;
}

function issue(command, value = 0) {
  engine.command(command,value);
  sync();
}

function resize({ density, limit }) {
  const scale = Math.min(devicePixelRatio, density, limit / Math.max(innerWidth,innerHeight));
  const w = Math.max(1,Math.round(innerWidth*scale)), h = Math.max(1,Math.round(innerHeight*scale));
  if (canvas.width !== w || canvas.height !== h) {
    canvas.width = w; canvas.height = h;
    repaint = true;
  }
}

function show(next, site, mode) {
  sounds.hush();
  $("toast").classList.remove("shown");
  const previous = page;
  page = next;
  if (playing) {
    controls.release();
    stopGuidance();
    issue(0);
    persist();
  }
  const oldY = book.scrollTop;
  const mapped = next === "map" || next === "pins";
  const havens = mapped ? engine.havens() : [];
  chart = mapped ? inspectSite(engine,state,pins,site,mode,next==="pins") : null;
  const times = next === "weather" || next === "garden" ? engine.forecast() : [];
  const animals = next === "wildlife" ? engine.wildlife() : [];
  plot=next==="garden" ? gardenState(site,mode) : null;
  journal(page,{options,state,name,belt,slot,slots,saved,playing,catalogue,havens,times,chart,animals,plot});
  if (mapped) paintMap(state,engine.survey(),$("map"),havens,chart);
  book.scrollTop = previous === next && next !== "pins" ? oldY : 0;
}

function gardenState(site=gardenSite,receipt="") {
  const summary=engine.garden();
  const bed=summary.beds.find(b=>b.site===site) || summary.beds[0];
  gardenSite=bed?.site;
  const distance=h=>Math.hypot(h.x-bed.x-.5,h.z-bed.z-.5,h.y-bed.y-3);
  const haven=bed && engine.havens().sort((a,b)=>distance(a)-distance(b))[0];
  return {...summary,bed,haven,receipt};
}

function tend(seed) {
  if (!plot?.bed) return;
  const bed=plot.bed, harvest=seed===3;
  const error=engine.tend(bed.site,seed);
  if (error) {
    $("warning").textContent=gardenErrors[error];
    $("warning").scrollIntoView({block:"nearest"});
    return;
  }
  const receipt=harvest ? state.creative ? blooms[bed.kind]+" harvested" :
    names[bed.item]+" × "+bed.amount+" added to your satchel" : "";
  sounds.cue(harvest?3:2,harvest?bed.item:1);
  show("garden",bed.site,receipt);
  book.scrollTop=0;
}

function walkToBed(){
  if (!plot?.bed) return;
  const bed=plot.bed;
  if (!engine.gardenRoute(bed.site)) {
    $("warning").textContent=state.flying?"Land and switch off flight to follow a trail.":
      "No clear route. Try walking closer or opening a path around this bed.";
    $("warning").scrollIntoView({block:"nearest"});
    return;
  }
  dismiss();
  sync();
  followGarden(state,bed,blooms[bed.kind]||"Garden bed");
}

function gardenRest() {
  if (!plot?.bed || plot.bed.kind<0 || plot.bed.stage>=3) return;
  if (!engine.wake(plot.bed.stage===0?4:0)) return show("garden");
  dismiss();
  sync();
  persist();
  const after=engine.garden().beds.find(b=>b.site===gardenSite);
  if (after) toast(after.stage>=3 ? blooms[after.kind]+" in bloom · Open Garden to harvest" :
    "A new bud · Rest until dawn",4200);
}

function dismiss() {
  if (book.open) book.close();
  page = "";
  lastFrame = performance.now();
  if (playing) {
    sounds.enable(options.audio);
    canvas.focus({preventScroll:true});
    controls.clear();
    controls.capture();
  }
}

function closePage() {
  if (page === "new") return show("worlds");
  if (page === "settings" && playing) return show("pause");
  dismiss();
}

function title() {
  persist();
  playing = false;
  photo = false;
  $("hud").style.visibility = "";
  controls.release();
  dismiss();
  engine.start(7031,0);
  sync();
  const record = slots[latest()];
  $("enter").firstElementChild.textContent = record ? "Continue" : "Begin journey";
  $("tagline").textContent = record ?
    record.name + " · Day " + record.day + (record.creative ? " · Free build" : " · Expedition") :
    "Find sunlit amber, build a home by the lake and bring three old towers back to life.";
  document.body.dataset.screen = "title";
  repaint = true;
}

function enter(index, worldName) {
  slot = index;
  name = worldName;
  gardenSite=undefined;
  pins = engine.pins();
  state = engine.state();
  state.tracked = pins.tracked;
  belt = state.belt;
  playing = true;
  cameraY = state.eye[1];
  document.body.dataset.screen = "play";
  dismiss();
  stopGuidance();
  updateHud(state,name,belt);
  drawGuide(state);
  lastSave = 0;
  persist();
  sounds.cue(6,0);
  repaint = true;
}

function open(index) {
  const record = slots[index];
  if (!record) return;
  if (!unpack(engine,record)) {
    toast("This file could not be read. You can still open your other worlds.",5600);
    return;
  }
  enter(index,record.name);
}

function equip(index) {
  if (index < 0 || index >= belt.length) return;
  issue(7,index);
  if (page === "bag") show("bag");
}

function choose(type) {
  if (!(type > 0 && type <= 15)) return;
  issue(9,type);
  if (page === "bag") show("bag");
}

function editPin(op,name) {
  if (page !== "pins" || !chart || (op!=="add" && !chart.saved)) return;
  const id = op==="add" ? chart.site : chart.saved.index;
  if (!engine.editPin(op,id,name)) {
    return toast("Use a name of 1–24 characters for a new spot.");
  }
  pins = engine.pins();
  show("pins",op==="remove" ? undefined : chart.site);
}

function walkToPin() {
  if (page !== "pins" || !chart?.saved) return;
  if (!engine.pinRoute(chart.site,true)) return toast("No walking route to this pin.");
  if (!chart.active) {
    engine.editPin("track",chart.saved.index);
    pins = engine.pins();
  }
  dismiss();
  sync();
  persist();
  followPin(state,pins.tracked);
}

function walkToAnimal(id) {
  if (page !== "wildlife") return;
  const animal = engine.wildlife()[id];
  if (!animal?.center) return;
  const visit = !!animal.day;
  if (!engine.watchAnimal(id,visit)) {
    $("warning").textContent = state.flying && !visit ? "Land and switch off flight to follow a trail." :
      "No clear lookout. Try from camp or make room around the animal.";
    return;
  }
  dismiss();
  sync();
  if (!visit) return followAnimal(state,animal,species[id]);
  cameraY = state.eye[1];
  persist();
}

function useCamera(journal=false,id=-1) {
  page = "camera";
  controls.release();
  stopGuidance();
  sounds.hush();
  issue(0);
  if (book.open) book.close();
  studio.open(state, time, options.fov, name, journal, id);
}

function action(id, value = 0) {
  if (["bag","guide","craft","plans","map","pause","settings","worlds","weather","pins","wildlife","garden"].includes(id)) {
    if (id === page && id !== "pause") return closePage();
    return show(id);
  }
  switch (id) {
    case "close": closePage(); break;
    case "pad-lost": show("pause"); toast("Controller disconnected"); break;
    case "pin-here": return show("pins",engine.pinSite(-1,-1));
    case "pin-select": return show("pins",pins.entries[value]?.site);
    case "pin-rename": return show("pins",chart.site,"rename");
    case "pin-remove": return show("pins",chart.site,"remove");
    case "pin-cancel": return show("pins",chart.site);
    case "pin-delete": return editPin("remove");
    case "pin-track": return editPin("track");
    case "pin-hide": return editPin("hide");
    case "pin-walk": return walkToPin();
    case "title": title(); break;
    case "enter": {
      const recent = latest();
      if (recent >= 0) return open(recent);
      enter(0,"Briarwater");
      break;
    }
    case "open": open(value); break;
    case "new": slot = value; show("new"); break;
    case "capture": controls.capture(); break;
    case "track": track(engine,state,action,toast); break;
    case "stride":
      if (active() && !photo && !$("stride").hidden) issue(10);
      break;
    case "slot": equip(value); break;
    case "cycle": equip((belt.indexOf(state.selected)+value+belt.length)%belt.length); break;
    case "equip": choose(value); break;
    case "pick": choose(state.target); break;
    case "place": stopGuidance(); issue(1); break;
    case "make": {
      engine.command(2,value);
      state = engine.state();
      const crafted = state.event === 3;
      const material = state.material;
      sounds.cue(state.event,material);
      show("craft");
      toast(crafted ? "Added to your satchel" : "Check the required materials");
      break;
    }
    case "relight":
      if (state.near < 0) toast("Step into a tower to set a lens");
      else if (state.creative || state.items[21] || state.signals & (1 << state.near)) issue(3);
      else show("craft");
      break;
    case "plant": return tend(value);
    case "harvest": return tend(3);
    case "garden-rest": return gardenRest();
    case "garden-haven":
      if (!plot?.haven || !engine.visitHaven(plot.haven.key)) return;
      sync();
      cameraY=state.eye[1];
      return show("garden");
    case "bed-walk": return walkToBed();
    case "bed-open":
      if (active()) show("garden",value);
      break;
    case "bench":
      if (page!=="plans") return;
      page="bench";
      book.close();
      return bench.open(state);
    case "design":
      if ((page !== "plans" && page!=="garden") || !catalogue[value]) return;
      planningFromGarden=page==="garden";
      page = "planner";
      book.close();
      planner.open(value,state,time);
      break;
    case "haven":
      if (page !== "map") return;
      if (!engine.visitHaven(value)) return toast("The entrance is blocked");
      dismiss();
      sync();
      cameraY = state.eye[1];
      break;
    case "travel":
      if (page) dismiss();
      issue(4,value);
      cameraY = state.eye[1];
      break;
    case "rest": dismiss(); issue(5); break;
    case "wake":
      if (page !== "weather") return;
      if (!engine.wake(value)) return toast("Find shelter by a lantern first.");
      dismiss();
      sync();
      persist();
      break;
    case "flight":
      if (!state.creative) return toast("Flight is available in free build");
      issue(6);
      toast(state.flying ? "Flight · hold jump to rise" : "Back on foot");
      break;
    case "wild-walk": return walkToAnimal(value);
    case "wild-camera":
      if (active()) return useCamera(true,value);
      break;
    case "wild-photo":
      if (page === "wildlife") return useCamera(true);
      break;
    case "camera":
      if (page === "pause") return useCamera();
      break;
    case "photo":
      stopGuidance();
      photo = !photo;
      $("hud").style.visibility = photo ? "hidden" : "";
      break;
    case "sound":
      options.audio = !options.audio;
      refreshOptions();
      write("settings",options);
      sounds.enable(options.audio);
      break;
    case "export":
      download(engine,name);
      break;
    case "import":
      if (!document.querySelector('[name="replace"]') || document.querySelector('[name="replace"]').checked) {
        $("import").click();
      } else toast("Confirm which saved world to replace first.");
      break;
  }
}

function connect() {
  for (const node of document.querySelectorAll("[data-icon]")) node.innerHTML = icon(node.dataset.icon);
  refreshOptions();
  studio = fieldCamera(canvas, engine, () => { repaint = true; }, () => {
    sync();
    persist();
  }, journal => show(journal ? "wildlife" : "pause"));
  controls = bindControls(canvas,options,active,action);
  catalogue = patterns(engine);
  bench=drawingBench(engine,catalogue,() => show("plans"),drawing=>{
    controls.release();
    planningFromGarden=false;
    page="planner";
    planner.open(drawing.id,state,time,drawing);
  });
  planner = createPlanner(canvas,engine,catalogue,sounds,() => { repaint = true; },(placed,proposal) => {
    if (!placed && proposal.id===catalogue.length){
      controls.release();
      page="bench";
      return bench.resume();
    }
    if (!placed) return show(planningFromGarden?"garden":"plans");
    if (proposal.id===5 || planningFromGarden) {
      if(proposal.id===5) gardenSite=(proposal.z*144+proposal.x)*56+proposal.y;
      return show("garden");
    }
    dismiss();
    sync();
    persist();
  });
  // A tap immediately after a fast swipe may release without a click.
  // Handle that finger on release, but retain keyboard button activation.
  let lastTap;
  const holds = new Set();
  document.addEventListener("pointerdown", event => {
    if (event.pointerType === "touch" && event.target.closest("#hud [data-hold]")) {
      holds.add(event.pointerId);
    }
  });
  document.addEventListener("pointercancel", event => holds.delete(event.pointerId));
  document.addEventListener("pointerup", event => {
    if (event.pointerType !== "touch") return;
    // The Walk button can turn into Frame under a held finger. Releasing
    // the walk must not also choose the newly revealed action.
    if (holds.delete(event.pointerId)) {
      lastTap = event;
      return;
    }
    const button = event.target.closest("#hud button[data-action], #studio button, #planner button, #desk button[data-draw]");
    if (!button || button.disabled || (button.closest("#hud") && !active())) return;
    if (!button.contains(document.elementFromPoint(event.clientX,event.clientY))) return;
    lastTap = event;
    button.click();
  });
  document.addEventListener("click", event => {
    // The tap may have opened a modal above the button. Consume only its
    // synthesized click, before it can dismiss the new dialog.
    if (!lastTap || !event.detail || Math.abs(event.timeStamp-lastTap.timeStamp)>480) return;
    if (Math.hypot(event.clientX-lastTap.clientX,event.clientY-lastTap.clientY)>4) return;
    lastTap = null;
    event.stopPropagation();
    event.preventDefault();
  },true);
  document.addEventListener("click", event => {
    const button = event.target.closest("[data-action]");
    if (button && !button.disabled) action(button.dataset.action,Number(button.dataset.value || 0));
  });
  book.addEventListener("cancel", e => { e.preventDefault(); closePage(); });
  book.addEventListener("click", e => {
    if (e.target === book) return closePage();
    if (chart && e.target.id==="map") show("pins",pickSite(engine,e.target,e,chart));
  });
  book.addEventListener("keydown", e => {
    if (!chart || e.target.id!=="map") return;
    const [dx,dz] = {ArrowLeft:[-1,0], ArrowRight:[1,0], ArrowUp:[0,-1], ArrowDown:[0,1]}[e.key] || [];
    if (dx===undefined) return;
    e.preventDefault();
    const x=chart.point?.x ?? Math.floor(state.eye[0]);
    const z=chart.point?.z ?? Math.floor(state.eye[2]);
    const cell=n=>Math.max(0,Math.min(143,n));
    show("pins",engine.pinSite(cell(x+dx),cell(z+dz)));
    $("map").focus({preventScroll:true});
  });
  book.addEventListener("change", e => {
    const id = e.target.id;
    if (id==="bed-site" && plot) {
      show("garden",Number(e.target.value));
      $("bed-site").focus({preventScroll:true});
      return;
    }
    if (!(id in options)) return;
    options[id] = e.target.type === "checkbox" ? e.target.checked : Number(e.target.value);
    if (id === "audio") sounds.enable(options.audio);
    write("settings",options);
    refreshOptions();
  });
  book.addEventListener("submit", e => {
    e.preventDefault();
    if (e.target.id === "pin-form") {
      return editPin(chart.saved?"rename":"add",String(new FormData(e.target).get("place")));
    }
    if (e.target.id !== "create") return;
    const form = new FormData(e.target);
    const title = String(form.get("name")).trim();
    if (!title) return toast("Give your world a name.");
    engine.start(Number(form.get("seed")),Number(form.get("mode") === "Free build"));
    enter(slot,title);
  });
  $("import").addEventListener("change", async e => {
    const file = e.target.files[0];
    e.target.value = "";
    if (!file || page !== "new") return;
    try {
      const data = file.size <= 6000000 && new Uint8Array(await file.arrayBuffer());
      if (page !== "new") return;
      if (data && engine.restore(data)) enter(slot,file.name.replace(/\.dusk$/i,"").slice(0,28) || "Restored valley");
      else toast("Invalid Duskvale save. Your world is unchanged.");
    } catch { toast("Unable to read that file."); }
  });
  addEventListener("resize",() => { repaint = true; });
  function suspend() {
    if (active()) show("pause");
    sounds.enable(false);
    lastFrame = performance.now();
  }
  addEventListener("blur",suspend);
  document.addEventListener("visibilitychange", () => {
    if (document.hidden) suspend();
    else lastFrame = performance.now();
  });
  addEventListener("pagehide",persist);
  canvas.addEventListener("webglcontextlost", event => {
    event.preventDefault();
    running = false;
    if (active()) show("pause");
    toast("Waiting for graphics to recover…");
  });
  canvas.addEventListener("webglcontextrestored", () => {
    render = renderView(canvas,engine);
    issue(8);
    running = true;
    requestAnimationFrame(frame);
  });
}

function frame(now) {
  if (!running) return;
  try {
    const dt = Math.min(.2, Math.max(0,(now - lastFrame)/1000));
    lastFrame = now;
    controls.poll(dt,state,page,planner,studio,bench);
    if (page === "planner") {
      const graphics = budget(now, options.quality, false);
      resize({...graphics, limit:Math.min(1280,graphics.limit)});
      if (repaint) {
        planner.draw(render,Math.min(graphics.quality,1));
        repaint = false;
      }
      requestAnimationFrame(frame);
      return;
    }
    if (page === "camera") {
      studio.draw(render,repaint);
      repaint = false;
      requestAnimationFrame(frame);
      return;
    }
    if (active()) {
      const commands = controls.sample(dt,state);
      steer(commands);
      engine.tick(...commands);
      sync();
      if (now - lastSave > 12000) persist();
      if (options.audio) sounds.ambient(state);
    }
    const graphics = budget(now,playing ? options.quality : Math.min(options.quality,2),active() && !document.hidden);
    resize(graphics);
    if (repaint || (!playing && !page && now - lastPaint > 65 && !matchMedia("(prefers-reduced-motion: reduce)").matches)) {
      time += Math.min(.16,(now-lastPaint)*.001);
      lastPaint = now;
      if (playing) {
        const vertical = state.eye[1]-cameraY;
        if (vertical > 0 && vertical < 1.25 && state.grounded) cameraY += vertical*(1-Math.exp(-18*dt));
        else cameraY = state.eye[1];
        const eye = [state.eye[0],cameraY,state.eye[2]];
        render({...state,eye},time,{...options,quality:graphics.quality,hideAim:photo});
        if (measure) {
          const detail = {
            timestamp:now, quality:graphics.quality, surface:[canvas.width,canvas.height],
            seed:state.seed, position:[...state.eye], speed:[...state.speed], yaw:state.yaw, pitch:state.pitch,
            signals:state.signals, near:state.near, items:[...state.items], revision:state.revision,
            changed:[...state.changed], cellAfterEdit:state.cellAfterEdit,
            target:state.target, focus:[...state.focus], selected:state.selected, belt:state.belt.slice(),
            swimming:state.swimming, underwater:state.underwater, grounded:state.grounded,
            tracked:state.tracked?.site ?? -1, atTrailEnd:state.atTrailEnd, observed:state.observed,
            trailStep:state.trailStep, trailLength:state.trailLength, walk:state.walk,
            rain:state.rain, clouds:state.clouds, snowline:state.snowline, shelter:state.shelter,
            flying:state.flying, hour:state.hour, day:state.day, built:state.built, mined:state.mined
          };
          canvas.dispatchEvent(new CustomEvent("duskvale-frame",{detail}));
        }
        flash = Math.max(0, flash - dt);
        $("edges").style.boxShadow = flash ? "inset 0 0 220px 60px rgba(255,217,125," + flash + ")" : "";
      } else {
        const portrait = canvas.width < canvas.height;
        const view = { ...state, eye: [70.5,21,103], pitch: portrait ? -.19 : -.143, yaw: portrait ? -.25 : -.58 };
        render(view,time,{ quality: graphics.quality, hideAim: true, fov: portrait ? 76 : 64 });
      }
      repaint = false;
    }
    requestAnimationFrame(frame);
  } catch (error) { failed(error); }
}

function failed(error) {
  running = false;
  if (book.open) book.close();
  document.body.dataset.screen = "loading";
  $("status").textContent = error.message || "Duskvale could not load.";
  console.error(error);
}

try {
  engine = await createEngine();
  render = renderView(canvas,engine);
  connect();
  title();
  frame(performance.now());
} catch (error) { failed(error); }
