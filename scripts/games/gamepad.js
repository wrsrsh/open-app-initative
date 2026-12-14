// Standard browser mapping. Only claim a pad after deliberate input.
// The games do not store the controller's ID, model or connected devices.
const clamp = (value, lo, hi) => Math.max(lo, Math.min(value, hi));
function axisPair(axes, offset) {
  const x = axes[offset] || 0, y = axes[offset + 1] || 0;
  const magnitude = Math.hypot(x,y);
  if (magnitude < .20) return [0,0];
  const scale = Math.min(1,(magnitude - .20) / .78) / magnitude;
  return [x * scale, y * scale];
}

function sample(device) {
  const [x,y] = axisPair(device.axes,0);
  const [rx,ry] = axisPair(device.axes,2);
  let mask = 0;
  for (let i=0; i<16; i++) {
    const b = device.buttons[i];
    if (b?.pressed || b?.value >= .55) mask |= 1 << i;
  }
  return {x,y,rx,ry,mask};
}

function direction(p) {
  if (p.down(12)) return "up";
  if (p.down(13)) return "down";
  if (p.down(14)) return "left";
  if (p.down(15)) return "right";
  if (Math.max(Math.abs(p.x),Math.abs(p.y)) < .54) return "";
  if (Math.abs(p.y) > Math.abs(p.x)) return p.y < 0 ? "up" : "down";
  return p.x < 0 ? "left" : "right";
}

export function gamepad(disconnect) {
  let index = null, previous = 0, blocked = false, focused = true;
  let last = "", repeat = 0, enabled = true;
  const using = () => document.body.hasAttribute("data-pad");
  const other = () => document.body.removeAttribute("data-pad");
  function release() {
    previous = 0;
    last = "";
    repeat = 0;
    // Changing screens while holding a stick or a button must not move
    // the player, place another platform or activate the next dialog.
    blocked = index !== null;
  }
  addEventListener("blur", () => { focused = false; release(); });
  addEventListener("focus", () => { focused = true; release(); });
  document.addEventListener("visibilitychange", release);
  addEventListener("pointerdown", other, true);
  addEventListener("keydown", other, true);

  function poll(dt) {
    if (!enabled || document.hidden || !focused) return null;
    let devices;
    try {
      devices = navigator.getGamepads?.();
    } catch {
      // A restricted frame can disallow access to gamepads.
      enabled = false;
    }
    const pads = Array.from(devices || []).filter(d => d?.connected && d.mapping === "standard");
    if (index !== null && !pads.some(d => d.index === index)) {
      const active = using();
      index = null;
      release();
      other();
      if (active) disconnect();
      return null;
    }
    for (const device of pads) {
      if (index !== null && device.index !== index) continue;
      const p = sample(device);
      const moving = p.mask || p.x || p.y || p.rx || p.ry;
      if (blocked) {
        if (!moving) blocked = false;
        return null;
      }
      if (index === null && !moving) continue;
      index = device.index;
      if (moving && !using()) document.body.setAttribute("data-pad","");
      const pressed = p.mask & ~previous;
      previous = p.mask;
      p.down = i => !!(p.mask & (1 << i));
      p.pressed = i => !!(pressed & (1 << i));
      p.direction = "";
      const next = direction(p);
      repeat -= dt;
      if (next && (next !== last || repeat <= 0)) {
        p.direction = next;
        repeat = next === last ? .105 : .36;
      }
      last = next;
      return p;
    }
    return null;
  }

  return {poll,release,using};
}

// Up/down follows the visible tab order, including controls below the fold.
// Left/right also changes the current selector without opening a native popup.
export function padMenu(p, root, cancel, preferred) {
  if (p.pressed(1) || p.pressed(9)) return cancel();
  if (!p.direction && !p.pressed(0)) return;
  const elements = [...root.querySelectorAll("button,select,input")]
    .filter(el => !el.disabled && el.tabIndex >= 0 && el.getClientRects().length);
  if (!elements.length) return;
  let node = elements.includes(document.activeElement) ? document.activeElement :
    (elements.includes(preferred) ? preferred : elements[0]);
  const horizontal = p.direction === "left" || p.direction === "right";
  const step = p.direction === "up" || p.direction === "left" ? -1 : 1;
  if (p.direction && !(horizontal && node.matches('select,input[type="range"]'))) {
    node = elements[(elements.indexOf(node)+step+elements.length)%elements.length];
    node.focus();
    return;
  }
  node.focus();
  if (horizontal && node.tagName === "SELECT") {
    const next = node.selectedIndex + step;
    node.selectedIndex = (next+node.options.length)%node.options.length;
  } else if (horizontal && node.type === "range") {
    const value = Number(node.value) + step * (Number(node.step) || 1);
    node.value = String(clamp(value, Number(node.min), Number(node.max)));
    node.dispatchEvent(new Event("input",{bubbles:true}));
  } else if (p.pressed(0) && node.matches('button,input[type="checkbox"]')) {
    node.click();
    return;
  } else return;
  node.dispatchEvent(new Event("change",{bubbles:true}));
}
