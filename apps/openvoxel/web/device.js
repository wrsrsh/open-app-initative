const key = "duskvale.v1.";

function read(name) {
  try { return JSON.parse(localStorage.getItem(key + name)); }
  catch { return null; }
}

export function write(name, data) {
  try {
    localStorage.setItem(key + name, JSON.stringify(data));
    return true;
  } catch { return false; }
}

export function preferences() {
  const raw = read("settings") || {};
  const number = (v, lo, hi, fallback) => Number.isFinite(v) && v >= lo && v <= hi ? v : fallback;
  return {
    quality: Math.round(number(raw.quality,0,3,3)),
    fov: number(raw.fov,55,95,65),
    sensitivity: number(raw.sensitivity,.3,2.5,1),
    audio: raw.audio !== false,
    touchEnabled: typeof raw.touchEnabled === "boolean" ? raw.touchEnabled : matchMedia("(pointer: coarse)").matches
  };
}

export function worlds() {
  return [0,1,2].map(i => {
    const entry = read("save" + i);
    return typeof entry?.name === "string" && typeof entry?.data === "string" ? entry : null;
  });
}

export function pack(engine, state, name) {
  const bytes = engine.save();
  let str = "";
  for (let i = 0; i < bytes.length; i += 16384) {
    str += String.fromCharCode(...bytes.subarray(i, i+16384));
  }
  return { name, day: state.day, creative: state.creative, data: btoa(str), updated: Date.now() };
}

export function unpack(engine, world) {
  try {
    const raw = atob(world.data);
    return engine.restore(Uint8Array.from(raw, ch => ch.charCodeAt(0)));
  } catch { return false; }
}

export function download(engine, name) {
  const link = document.createElement("a");
  link.href = URL.createObjectURL(new Blob([engine.save()], { type: "application/octet-stream" }));
  link.download = (name.replace(/[^\w -]/g, "").trim() || "Valley") + ".dusk";
  link.click();
  setTimeout(() => URL.revokeObjectURL(link.href), 5000);
}

// All cues use synthesized partials. Nothing is fetched or played before a gesture.
export function soundscape() {
  let context, master;
  let chord = 0, next = 0;
  function enable(yes) {
    if (!yes) {
      if (context) context.suspend().catch(() => {});
      return;
    }
    try {
      if (!context) {
        context = new AudioContext();
        master = context.createGain();
        master.gain.value = .20;
        master.connect(context.destination);
      }
      context.resume().catch(() => {});
    } catch { /* The game remains playable without audio. */ }
  }
  function note(hz, length, delay = 0, volume = .42, shape = "sine", attack = .009, drop = 1) {
    if (!context || context.state === "suspended") return;
    const tone = context.createOscillator();
    const envelope = context.createGain();
    const t = context.currentTime + delay;
    tone.type = shape;
    tone.frequency.setValueAtTime(hz,t);
    tone.frequency.exponentialRampToValueAtTime(hz * drop,t+length);
    envelope.gain.setValueAtTime(.0001,t);
    envelope.gain.exponentialRampToValueAtTime(volume,t+attack);
    envelope.gain.exponentialRampToValueAtTime(.0001,t+length);
    tone.connect(envelope).connect(master);
    tone.start(t);
    tone.stop(t+length+.02);
  }
  function cue(id, material) {
    if (id === 1 || id === 2) {
      note(id === 1 ? 210 : 155,.17,0,.65,"triangle",.004,.36);
      if ([8,9,10].includes(material)) note(880,.42,.03,.27,"sine");
    } else if ([3,4,5,6,7,16].includes(id)) {
      const scale = id === 5 ? [261.63,329.63,392,523.25,659.26,783.99] :
        id === 4 ? [329.63,493.88,659.26,987.77] : [392,523.25];
      scale.forEach((hz,i) => {
        note(hz,1.5,i*.14,.36);
        note(hz*2.01,.9,i*.14,.12);
      });
    } else if (id) note(205,.19,0,.25,"sine",.01,.65);
  }
  function ambient(hour) {
    if (!context || context.state !== "running" || context.currentTime < next) return;
    const tones = [[130.81,196,293.66,329.63],[110,164.81,246.94,293.66],
      [87.31,130.81,196,261.63],[98,146.83,220,293.66]][chord % 4];
    const evening = hour < 6 || hour > 18;
    tones.forEach((hz, i) => note(hz, 10+i, i*.7, evening ? .085 : .06, "sine", 2.2));
    if (!evening) note(tones[3]*2,4,4,.055,"triangle",.25);
    next = context.currentTime + 10;
    chord++;
  }
  return { enable, cue, ambient };
}
