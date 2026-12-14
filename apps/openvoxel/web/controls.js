export function bindControls(canvas, options, active, action) {
  const keys = new Set();
  const held = new Map();
  let dx = 0, dy = 0, mining = false, moving = null, looking = null, wheel = 0;
  const axis = { forward: 0, right: 0 };
  const stick = document.getElementById("stick");
  const knob = stick.firstElementChild;
  const locked = () => document.pointerLockElement === canvas;

  function clear() {
    keys.clear();
    held.clear();
    mining = false;
    moving = null;
    looking = null;
    dx = dy = wheel = axis.forward = axis.right = 0;
    knob.style.transform = "";
  }
  function capture() {
    if (!active() || locked() || options.touchEnabled) return;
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
      Escape: "pause", KeyB: "bag", Tab: "bag", KeyC: "craft", KeyM: "map", KeyH: "guide", KeyN: "plans", KeyT: "weather", KeyJ: "pins",
      KeyF: "flight", KeyG: "track", KeyE: "relight", KeyR: "travel", KeyP: "photo", KeyV: "place"
    }[code];
  }
  addEventListener("keydown", e => {
    if (e.metaKey || e.altKey || (!active() && e.target.matches("input, select"))) return;
    if (!active()) {
      if (document.getElementById("book").open) {
        if (e.code === "Tab") return;
        if (e.code === "Escape" || e.repeat) return;
        const binding = selectedBinding(e.code);
        if (["bag","craft","plans","map","guide","weather","pins"].includes(binding) && document.body.dataset.screen === "play") {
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
    else if (e.button === 0) mining = true;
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
  function sample(dt) {
    const pressed = name => Number(keys.has(name));
    const touch = [...held.values()];
    const look = (pressed("ArrowRight")-pressed("ArrowLeft")) * dt * 1.85;
    const tilt = (pressed("ArrowUp")-pressed("ArrowDown")) * dt * 1.55;
    const approach = touch.includes("approach") && !document.getElementById("approach").hidden;
    const taking = touch.includes("take") && !document.getElementById("take").hidden;
    const flags = (keys.has("Space") || touch.includes("jump") ? 1 : 0) |
      (keys.has("KeyX") || touch.includes("descend") ? 2 : 0) |
      (keys.has("ShiftLeft") || keys.has("ShiftRight") ? 4 : 0) |
      (mining || taking || keys.has("KeyQ") || touch.includes("mine") ? 8 : 0);
    const input = [
      dt, approach ? 1 : pressed("KeyW") - pressed("KeyS") + axis.forward,
      pressed("KeyD") - pressed("KeyA") + axis.right,
      flags, dx * options.sensitivity + look, dy * options.sensitivity + tilt
    ];
    dx = dy = 0;
    return input;
  }
  return { clear, sample, capture, release };
}
