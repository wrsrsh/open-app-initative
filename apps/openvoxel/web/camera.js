import { species } from "./wildlife.js";

// A frozen view of the current expedition. The camera has a local orientation
// and lens. Recording a sighting is an explicit action separate from PNG export.
const $ = id => document.getElementById(id);
const shapes = {
  wide: [1920,1080], square: [1600,1600], portrait: [1440,1800]
};

export function fieldCamera(canvas, engine, invalidate, onNote, onClose) {
  const area = $("exposure"), frame = $("framing"), angle = $("field-angle");
  const status = $("camera-status"), grid = $("grid"), save = $("save-shot");
  const formats = [...document.querySelectorAll("[data-shape]")];
  const sighting = $("sighting");
  let view, shape, yaw, pitch, render, start, subject;

  function inspect(record=false) {
    const [w,h] = shapes[shape];
    return engine.sighting(yaw,pitch,Number(angle.value),w/h,Number(record));
  }
  function log() {
    if (!view || sighting.hidden) return;
    if (view.observed & (1 << subject)) {
      view.journal = true;
      return close();
    }
    const seen = inspect(true);
    if (seen < 0) return;
    view.observed |= 1 << seen;
    view.journal = true;
    onNote();
    refresh();
    status.textContent = view.observed === 15 ? "All four logged" : "Sighting logged";
  }

  function refresh() {
    status.textContent = document.body.classList.contains("touch") ? "Swipe to aim" : "Drag or use arrows";
    $("degrees").textContent = angle.value + "°";
    subject = inspect();
    sighting.hidden = subject < 0;
    if (subject >= 0) {
      const done = view.observed & (1 << subject);
      const pad = document.body.hasAttribute("data-pad");
      sighting.textContent = (pad ? "Y · " : "") + (done ?
        "✓ " + species[subject] + " · Journal" : "Log " + species[subject]);
    }
    invalidate();
  }
  function format(next) {
    shape = next;
    for (const button of formats) {
      button.setAttribute("aria-pressed", String(button.dataset.shape === shape));
    }
    $("dimensions").textContent = shapes[shape].join(" × ");
    refresh();
  }
  function reset() {
    yaw = view.yaw;
    pitch = view.pitch;
    angle.value = view.fov;
    refresh();
  }
  function look(dx, dy) {
    yaw += dx;
    pitch = Math.max(-1.56, Math.min(1.56, pitch + dy));
    refresh();
  }
  function open(state, time, fov, name, journal=false, id=-1) {
    view = {state, time, fov, name, journal, yaw:state.yaw, pitch:state.pitch, observed:state.observed};
    const center = id >= 0 && engine.wildlife()[id]?.center;
    if (center) {
      const [x,y,z] = center.map((v,i)=>v-state.eye[i]);
      view.yaw = Math.atan2(x,-z);
      view.pitch = Math.atan2(y,Math.hypot(x,z));
      const span = id === 2 ? 1.54 : 1.28;
      view.fov = Math.round(Math.atan2(span,Math.hypot(x,y,z))*360/Math.PI);
    }
    yaw = view.yaw;
    pitch = view.pitch;
    document.body.dataset.screen = "camera";
    save.disabled = true;
    format(innerHeight > innerWidth ? "portrait" : "wide");
    reset();
    frame.focus();
  }
  function close() {
    const journal = view.journal;
    start = view = render = null;
    sighting.hidden = true;
    for (const prop of ["left", "top", "width", "height"]) canvas.style.removeProperty(prop);
    document.body.dataset.screen = "play";
    onClose(journal);
  }
  function expose(size) {
    const [w, h] = size;
    if (canvas.width !== w) canvas.width = w;
    if (canvas.height !== h) canvas.height = h;
    render({...view.state, yaw, pitch}, view.time, {quality:2, fov:Number(angle.value), hideAim:true});
  }
  let screenWidth, screenHeight;
  function draw(renderView,force) {
    // A phone can present at its new dimensions before dispatching resize.
    // Refit the frozen picture immediately, even without an input event.
    if (!force && screenWidth === innerWidth && screenHeight === innerHeight) return;
    screenWidth = innerWidth;
    screenHeight = innerHeight;
    render = renderView;
    const [w, h] = shapes[shape];
    const box = area.getBoundingClientRect();
    const fit = Math.min(box.width / w, box.height / h);
    const width = w * fit, height = h * fit;
    area.toggleAttribute("data-side",box.width-width>344 && box.height-height<110);
    frame.style.width = canvas.style.width = width + "px";
    frame.style.height = canvas.style.height = height + "px";
    canvas.style.left = box.left + (box.width - width) / 2 + "px";
    canvas.style.top = box.top + (box.height - height) / 2 + "px";
    const density = Math.min(fit * devicePixelRatio, 1024 / Math.max(w,h));
    expose([Math.max(1,Math.round(w*density)), Math.max(1,Math.round(h*density))]);
    save.disabled = false;
  }
  function capture() {
    // Export the exact same projection at print resolution, on demand.
    // Read the WebGL buffer immediately, before the browser presents it.
    try {
      expose(shapes[shape]);
      const link = document.createElement("a");
      link.href = canvas.toDataURL("image/png");
      if (!link.href.startsWith("data:image/png")) throw Error("No image returned");
      const name = view.name.replace(/[^\p{L}\p{N} -]/gu, "").trim() || "Duskvale";
      link.download = name + " day " + view.state.day + " " + shape + ".png";
      link.click();
      status.textContent = "PNG prepared";
    } catch {
      status.textContent = "Unable to save image";
    } finally {
      invalidate();
    }
  }

  for (const button of formats) button.addEventListener("click", () => format(button.dataset.shape));
  grid.addEventListener("click", () => {
    const show = frame.classList.toggle("thirds");
    grid.setAttribute("aria-pressed", String(show));
  });
  $("realign").addEventListener("click", reset);
  $("leave-studio").addEventListener("click", close);
  save.addEventListener("click", capture);
  sighting.addEventListener("click", log);
  angle.addEventListener("input", refresh);

  frame.addEventListener("wheel", event => {
    event.preventDefault();
    angle.value = Number(angle.value) + Math.sign(event.deltaY)*3;
    refresh();
  }, {passive:false});
  frame.addEventListener("pointerdown", event => {
    if (start || event.button !== 0) return;
    frame.focus();
    frame.setPointerCapture(event.pointerId);
    start = event;
  });
  frame.addEventListener("pointermove", event => {
    if (event.pointerId !== start?.pointerId) return;
    const radians = Number(angle.value) * Math.PI / 180 / frame.clientHeight;
    look((event.clientX-start.clientX)*radians, (start.clientY-event.clientY)*radians);
    start = event;
  });
  frame.addEventListener("lostpointercapture", () => { start = null; });
  addEventListener("keydown", event => {
    if (!view || event.ctrlKey || event.altKey || event.metaKey) return;
    if (event.code === "Escape") {
      event.preventDefault();
      close();
      return;
    }
    if (event.code === "KeyL" && !event.repeat) {
      event.preventDefault();
      return log();
    }
    if (event.target === angle) return;
    const step = event.shiftKey ? .012 : .045;
    const pan = {ArrowRight:1, ArrowLeft:-1}[event.code] || 0;
    const tilt = {ArrowUp:1, ArrowDown:-1}[event.code] || 0;
    if (!pan && !tilt) return;
    event.preventDefault();
    look(pan*step, tilt*step);
  });
  return {open, draw, look, close, log};
}
