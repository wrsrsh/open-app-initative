import { gamepad, padMenu } from "./gamepad.js";

export function bindControls(canvas, options, active, action) {
  const keys = new Set();
  const held = new Map();
  let dx = 0, dy = 0, mining = false, moving = null, looking = null, wheel = 0;
  const axis = { forward: 0, right: 0 };
  const stick = document.getElementById("stick");
  const knob = stick.firstElementChild;
  const locked = () => document.pointerLockElement === canvas;
  let pad = null, tapMine = false, gathering = "";
  const controller = gamepad(() => {
    clear();
    if (active()) action("pad-lost");
  });

  function clear() {
    keys.clear();
    held.clear();
    mining = tapMine = false;
    gathering = "";
    controller.release();
    pad = null;
    moving = null;
    looking = null;
    dx = dy = wheel = axis.forward = axis.right = 0;
    knob.style.transform = "";
  }
  function capture() {
    if (!active() || locked() || options.touchEnabled || controller.using()) return;
    const rejected = () => document.body.classList.add("unlocked");
    if (!canvas.requestPointerLock) return rejected();
    try { canvas.requestPointerLock()?.catch(rejected); }
    catch { rejected(); }
  }
  function release() {
    clear();
    if (locked()) document.exitPointerLock();
  }
  document.addEventListener("pointerlockchange", () => {
    document.body.classList.toggle("unlocked", !locked());
    if (!locked() && active() && !options.touchEnabled) action("pause");
    if (locked() && !active()) release();
  });
  document.addEventListener("pointerlockerror", () => document.body.classList.add("unlocked"));

  function selectedBinding(code) {
    return {
      Escape: "pause", KeyB: "bag", Tab: "bag", KeyC: "craft", KeyM: "map", KeyH: "guide", KeyN: "plans", KeyT: "weather", KeyJ: "pins", KeyL: "wildlife", KeyU: "garden",
      KeyF: "flight", KeyG: "track", KeyY: "stride", KeyE: "relight", KeyR: "travel", KeyP: "photo", KeyV: "place"
    }[code];
  }
  addEventListener("keydown", e => {
    if (e.metaKey || e.altKey || (!active() && e.target.matches("input, select"))) return;
    if (!active()) {
      if (document.getElementById("book").open) {
        if (e.code === "Tab") return;
        if (e.code === "Escape" || e.repeat) return;
        const binding = selectedBinding(e.code);
        if (["bag","craft","plans","map","guide","weather","pins","wildlife","garden"].includes(binding) && document.body.dataset.screen === "play") {
          e.preventDefault();
          action(binding);
        }
      } else if (e.code === "Enter" && document.body.dataset.screen === "title" && !e.target.matches("button")) {
        action("enter");
      }
      return;
    }
    if (e.ctrlKey) {
      if (e.code === "KeyS") { e.preventDefault(); action("export"); }
      return;
    }
    e.preventDefault();
    if (e.repeat) return;
    keys.add(e.code);
    if (e.code === "KeyQ") tapMine = true;
    if (/^Digit[1-7]$/.test(e.code)) action("slot", Number(e.code.slice(-1))-1);
    const binding = selectedBinding(e.code);
    if (binding) action(binding,0);
  });
  addEventListener("keyup", e => keys.delete(e.code));
  addEventListener("blur", clear);
  canvas.addEventListener("contextmenu", e => e.preventDefault());
  canvas.addEventListener("wheel", e => {
    if (!active()) return;
    e.preventDefault();
    wheel += e.deltaY * (e.deltaMode ? 40 : 1);
    if (Math.abs(wheel) >= 32) {
      action("cycle", Math.sign(wheel));
      wheel = 0;
    }
  }, { passive: false });

  canvas.addEventListener("pointerdown", e => {
    if (!active()) return;
    if (e.pointerType === "touch" || options.touchEnabled) {
      if (!looking) {
        looking = { id: e.pointerId, x: e.clientX, y: e.clientY };
        canvas.setPointerCapture(e.pointerId);
      }
    } else if (!locked()) capture();
    else if (e.button === 0) mining = tapMine = true;
    else if (e.button === 2) action("place");
    else if (e.button === 1) action("pick");
  });
  addEventListener("mousemove", e => {
    if (locked() && active()) {
      dx += e.movementX * .0024;
      dy -= e.movementY * .0024;
    }
  });
  document.querySelectorAll("[data-hold]").forEach(button => {
    button.addEventListener("pointerdown", e => {
      if (!active()) return;
      button.setPointerCapture(e.pointerId);
      held.set(e.pointerId,button.dataset.hold);
      if (["mine","take"].includes(button.dataset.hold)) tapMine = true;
    });
  });
  function moveStick(e) {
    const rect = stick.getBoundingClientRect();
    const x = e.clientX - rect.x - rect.width/2;
    const y = e.clientY - rect.y - rect.height/2;
    const r = rect.width * .30;
    const mag = Math.max(r, Math.hypot(x,y));
    axis.forward = -y / mag;
    axis.right = x / mag;
    knob.style.transform = "translate(" + (axis.right*r) + "px," + (-axis.forward*r) + "px)";
  }
  stick.addEventListener("pointerdown", e => {
    stick.setPointerCapture(e.pointerId);
    moving = e.pointerId;
    moveStick(e);
  });
  addEventListener("pointermove", e => {
    if (!active()) return;
    if (moving === e.pointerId) moveStick(e);
    if (looking?.id === e.pointerId) {
      dx += (e.clientX - looking.x) * .005;
      dy -= (e.clientY - looking.y) * .005;
      looking.x = e.clientX; looking.y = e.clientY;
    }
  });
  function up(e) {
    if (e.button === 0) mining = false;
    held.delete(e.pointerId);
    if (looking?.id === e.pointerId) looking = null;
    if (moving === e.pointerId) {
      knob.style.transform = "";
      moving = null;
      axis.forward = axis.right = 0;
    }
  }
  addEventListener("pointerup", up);
  addEventListener("pointercancel", up);
  function poll(dt,state,page,planner,studio,bench) {
    pad = controller.poll(dt);
    if (!pad) return;
    const p = pad, book = document.getElementById("book");
    if (book.open) {
      if (p.pressed(4) || p.pressed(5)) {
        const tabs = [...book.querySelectorAll("#tabs button")];
        if (tabs.length) {
          const current = tabs.findIndex(tab=>tab.classList.contains("active"));
          return tabs[(current + (p.pressed(5)?1:-1) + tabs.length) % tabs.length].click();
        }
      }
      return padMenu(p,book,()=>action("close"),book.querySelector(".close"));
    }
    if (page === "bench") return bench.control(p,padMenu);
    if (page === "planner") {
      const actions = {0:"confirm",1:"close",2:"turn",3:"undo",4:"previous",5:"next",11:"center"};
      for (const [button,cmd] of Object.entries(actions)) {
        if (p.pressed(Number(button))) return planner.action(cmd);
      }
      if (p.direction) planner.action(p.direction);
      return;
    }
    if (page === "camera") {
      if (p.rx || p.ry) studio.look(p.rx*dt,-p.ry*dt);
      if (p.pressed(2)) return document.getElementById("grid").click();
      if (p.pressed(3)) return studio.log();
      return padMenu(p,document.getElementById("studio"),studio.close,document.getElementById("realign"));
    }
    if (!active()) {
      if (p.pressed(9)) return action("enter");
      return padMenu(p,document.getElementById("title"),()=>action("settings"),document.getElementById("enter"));
    }
    if (p.pressed(9)) return action("pause");
    if (p.pressed(2)) return action("track");
    if (p.pressed(3)) return action("bag");
    if (p.pressed(4) || p.pressed(5)) return action("cycle",p.pressed(4)?-1:1);
    if (p.pressed(6)) return action("place");
    if (p.pressed(7)) tapMine = true;
    if (p.pressed(8)) return action(state.creative?"flight":"craft");
    if (p.pressed(10) && !p.x && !p.y) return action("stride");
    if (p.pressed(11)) return action("pick");
    if (p.pressed(12)) return action("plans");
    if (p.pressed(13)) return action("weather");
    if (p.pressed(14)) return action("pins");
    if (p.pressed(15)) return action("map");
  }
  function sample(dt,state) {
    const curve = n => n*(.32+.68*Math.abs(n));
    const dxPad = pad ? curve(pad.rx)*options.sensitivity*2.35*dt : 0;
    const dyPad = pad ? -curve(pad.ry)*options.sensitivity*1.98*dt : 0;
    const strafe = pad && (Math.abs(pad.x)>.12 || Math.abs(pad.y)<.64) ? pad.x : 0;
    const pressed = name => Number(keys.has(name));
    const touch = [...held.values()];
    const look = (pressed("ArrowRight")-pressed("ArrowLeft")) * dt * 1.85;
    const tilt = (pressed("ArrowUp")-pressed("ArrowDown")) * dt * 1.55;
    const approach = touch.includes("approach") && !document.getElementById("approach").hidden;
    const taking = touch.includes("take") && !document.getElementById("take").hidden;
    let gather = mining || taking || keys.has("KeyQ") || touch.includes("mine") || pad?.down(7);
    if (options.tapGather) {
      // Latch exactly one reachable block. Turning away, cancelling or
      // exposing the next block behind it all end the original request.
      const target = state.target > 0 && state.target < 16 ? state.focus.join(",") : "";
      if (tapMine) gathering = gathering ? "" : target;
      if (target !== gathering || dx || dy || look || tilt || dxPad || dyPad) gathering = "";
      gather = !!gathering;
    }
    tapMine = false;
    const flags = (keys.has("Space") || touch.includes("jump") || pad?.down(0) ? 1 : 0) |
      (keys.has("KeyX") || touch.includes("descend") || pad?.down(1) ? 2 : 0) |
      (keys.has("ShiftLeft") || keys.has("ShiftRight") || pad?.down(10) ? 4 : 0) |
      (gather ? 8 : 0);
    const input = [
      dt, approach ? 1 : pressed("KeyW") - pressed("KeyS") + axis.forward - (pad?.y||0),
      pressed("KeyD") - pressed("KeyA") + axis.right + strafe,
      flags, dx * options.sensitivity + look + dxPad, dy * options.sensitivity + tilt + dyPad
    ];
    dx = dy = 0;
    return input;
  }
  return { clear, poll, sample, capture, release };
}
