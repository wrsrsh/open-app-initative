// Bindings for the Rust session. Copy short-lived views before Wasm can grow memory.
export const names = [
  "Air", "Sod", "Loam", "Shale", "Fir", "Fir boughs", "Sand", "Planks", "Skyglass",
  "Lantern", "Amber", "Clay tiles", "Snow", "Maple", "Chalk", "Basalt",
  "Foundation", "Old stone", "Lens cradle", "Signal", "Water", "Sun lens"
];

export const colors = [
  "#ffffff", "#9eaf57", "#a46e51", "#899198", "#97614b", "#38836b", "#e8c78e",
  "#cb8c59", "#a2e6de", "#ffbc50", "#ff9a37", "#c35837", "#e8f3ff", "#dc702a",
  "#d2c6a8", "#505267", "#535266", "#c1ac8b", "#6b6576", "#ffe375", "#368c9d",
  "#ffdb61"
];

export const sites = ["The West Arch", "Ridgeway", "High Bell"];
export const recipes = [
  [21, 1, [[10, 2], [6, 2]]], [7, 6, [[4, 1]]], [9, 3, [[10, 1], [3, 1]]],
  [8, 4, [[6, 2], [10, 1]]], [11, 6, [[2, 2], [3, 1]]]
];

export async function createEngine() {
  const reply = await fetch("./duskvale.wasm");
  if (!reply.ok) throw new Error("Duskvale needs its compiled world engine.");
  const { instance } = await WebAssembly.instantiate(await reply.arrayBuffer());
  const wasm = instance.exports;
  wasm.start(7031, 0);
  const bytes = (ptr, length) => new Uint8Array(wasm.memory.buffer, ptr, length);
  return {
    memoryBytes: () => wasm.memory.buffer.byteLength,
    start: wasm.start,
    command: wasm.command,
    tick: wasm.tick,
    waypoint() {
      const ptr = wasm.waypoint();
      return ptr ? [...new Float32Array(wasm.memory.buffer, ptr, 3)] : null;
    },
    state() {
      const ptr = wasm.snapshot();
      const s = new Float32Array(wasm.memory.buffer, ptr, 124).slice();
      return {
        seed: wasm.seed() >>> 0,
        eye: s.subarray(0, 3), yaw: s[3], pitch: s[4], hour: s[5], day: s[6],
        creative: !!s[7], flying: !!s[8], selected: s[9], progress: s[10], near: s[11],
        focus: s.subarray(12, 15), target: s[15], signals: s[16],
        mined: s[17], built: s[18], revision: s[19], event: s[20], material: s[21],
        changed: s.subarray(22, 25), underwater: !!s[25], grounded: !!s[26],
        swimming: !!s[27], items: s.subarray(28, 50),
        sites: [s.subarray(50, 53), s.subarray(53, 56), s.subarray(56, 59)],
        lights: s.subarray(60, 108), belt: [...s.subarray(108,115)], objective: s[115],
        atTrailEnd: !!s[116], speed: s.subarray(117,120), cellAfterEdit: s[123]
      };
    },
    mesh(submit) {
      let id;
      let updated = 0;
      while ((id = wasm.next_chunk()) >= 0) {
        // Solid blocks, transparent surfaces and two-sided grass cutouts.
        for (let layer = 0; layer < 3; layer++) {
          submit(id, layer, bytes(wasm.faces(layer), wasm.count(layer) * 12));
        }
        updated++;
      }
      return updated;
    },
    survey() {
      return bytes(wasm.survey(), 144 * 144 * 2).slice();
    },
    save() {
      const len = wasm.save();
      return bytes(wasm.buffer(0), len).slice();
    },
    restore(data) {
      const ptr = wasm.buffer(data.length);
      if (!ptr || !data.length) return false;
      bytes(ptr, data.length).set(data);
      return !!wasm.restore();
    }
  };
}
