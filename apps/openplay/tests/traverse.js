async ({width, height}) => {
  document.head.innerHTML = '<meta name="viewport" content="width=device-width, initial-scale=1">';
  document.body.style = "margin:0;overflow:hidden";
  document.body.innerHTML = '<canvas style="display:block"></canvas>';
  const canvas = document.querySelector("canvas");
  canvas.width = width;
  canvas.height = height;
  const [{ createEngine }, { renderView }] = await Promise.all([import("./engine.js"), import("./view.js")]);
  const engine = await createEngine();
  const render = renderView(canvas, engine);
  const gl = canvas.getContext("webgl2");
  const debug = gl.getExtension("WEBGL_debug_renderer_info");
  const renderer = gl.getParameter(debug ? debug.UNMASKED_RENDERER_WEBGL : gl.RENDERER);
  const pixel = new Uint8Array(4);
  const nextFrame = () => new Promise(resolve => requestAnimationFrame(() => resolve(performance.now())));
  const round = value => Math.round(value * 1000) / 1000;
  const memory = () => ({
    wasm_linear_bytes: engine.counters().wasmBytes,
    js_heap_used_bytes: performance.memory?.usedJSHeapSize ?? null
  });
  const output = {
    renderer, viewport: [width, height], buffer: [gl.drawingBufferWidth, gl.drawingBufferHeight],
    dpr: devicePixelRatio, warmup_frames: 8, frames: [],
    timing: "Native clock, release engine + WebGL, no HUD. Completed includes 1 px synchronous readPixels. Frame interval is start to next rAF start.",
    unavailable: ["GPU resident bytes", "process RSS", "GPU-only time"]
  };
  if (canvas.clientWidth !== width || canvas.clientHeight !== height ||
      gl.drawingBufferWidth !== width || gl.drawingBufferHeight !== height) {
    throw new Error("Requested and observed drawing sizes differ.");
  }
  Object.assign(output, {
    course: "Blank yard, peach peaks", seed: null, quality: "High, 1536 px shadows",
    controls: [
      "Frames 0–11 preview and place a deck, spring, and ribbon flag, then undo and redo.",
      "12–15 orbit the editor camera, 16–19 press forward.",
      "20–23 pause simulation, 24–29 resume with the previously held movement released.",
      "30–55 restart and glide twice to pass the flag and land under the arch. 56–59 celebrate."
    ],
    input_scope: "Scripted engine controls. tests/play.py separately validates actual W key release, touch and mouse."
  });
  engine.open(4, 0);
  engine.mode(2);
  engine.edit("theme", 1);
  let state = engine.state(), time = 0;
  const still = [0,0,0];
  let pausedPose = null;
  const pads = [
    {kind:0, x:-6, ink:1}, {kind:1, x:6, ink:4}, {kind:3, x:0, ink:5, ribbon:true}
  ].map(p => ({h:0, z:0, w:4, d:4, turn:0, ribbon:false, ...p}));
  function advance(frame) {
    let dt = .05;
    if (frame < 9) {
      const pad = pads[Math.floor(frame/3)];
      if (engine.pad(pad, {preview: frame%3 !== 2})) throw new Error("Unexpected placement failure");
    } else if (frame === 10) {
      if (engine.edit("undo")) throw new Error("Undo failed");
    } else if (frame === 11) {
      if (engine.edit("redo")) throw new Error("Redo failed");
    } else if (frame >= 16) {
      if (frame === 16 || frame === 30) engine.mode(1);
      if (frame < 20) {
        engine.advance(dt, 1, 0, 0, 0);
      } else if (frame < 24) {
        dt = 0;
      } else if (frame < 30) {
        engine.advance(dt, 0, 0, 0, 0);
      } else {
        const j = frame < 56 ? (frame-30)%13 : 13;
        dt = j < 2 ? .095 : j < 8 ? .10 : j < 12 ? .20 : .05;
        engine.advance(dt, j < 8 ? 1 : 0, 0, j >= 2 && j < 12 ? 1 : 0, 0);
      }
    }
    time += dt;
    state = engine.state();
  }
  function paint() {
    const [x,y,z] = state.feet;
    const phone = height > width;
    const rig = state.mode === 2 ?
      {target:still, yaw:-.22+time*.19, pitch:1.01, radius:phone?37:26, fov:55} :
      {target:[x,y+1.03,z-(phone?1.35:1.63)], yaw:0, pitch:.36, radius:phone?11:10, fov:phone?70:58};
    render(state, time, {rig, quality:2});
    const submitted = performance.now();
    gl.readPixels(width >> 1, height >> 1, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, pixel);
    return submitted;
  }
  for (let i=0; i<output.warmup_frames; ++i) {
    await nextFrame();
    paint();
  }
  const stats = () => ({
    pads: state.length, ...memory(), static_triangles: engine.counters().staticTriangles,
    moving_triangles: engine.counters().movingTriangles
  });
  output.start = stats();
  let start = await nextFrame();
  for (let i=0; i<60; ++i) {
    const previous = state.revision;
    advance(i);
    const ticked = performance.now();
    const submitted = paint();
    const end = performance.now();
    const row = {
      i, simulation: round(ticked-start), submit: round(submitted-ticked),
      readback: round(end-submitted), completed: round(end-start),
      stage: i < 16 ? "edit" : i < 20 ? "run" : i < 24 ? "pause" : i < 30 ? "coast" : "race",
      edit: previous !== state.revision, revision: state.revision, ...stats(),
      seconds: round(state.seconds), position: [...state.feet].map(round),
      velocity: [...state.velocity].map(round), flags: state.passed, ribbons: state.collected
    };
    if (i === 19) pausedPose = JSON.stringify([row.seconds,row.position,row.velocity]);
    if (i >= 20 && i < 24 && JSON.stringify([row.seconds,row.position,row.velocity]) !== pausedPose) {
      throw new Error("Unexpected movement during pause");
    }
    if (gl.getError() !== gl.NO_ERROR || gl.isContextLost()) throw new Error("WebGL failure");
    const next = await nextFrame();
    row.frame_interval = round(next-start);
    output.frames.push(row);
    start = next;
  }
  output.end = {
    ...stats(), flags: state.passed, ribbons: state.collected, falls: state.falls,
    complete: state.complete, seconds: round(state.seconds)
  };
  if (output.frames[8].pads !== 5 || output.frames[10].pads !== 4 ||
      output.frames[19].velocity[2] >= -7 || output.frames[29].velocity[2] !== 0 ||
      state.passed !== 1 || state.collected !== 1 || !state.complete || state.falls !== 0) {
    throw new Error("The test did not complete the expected edits, pause and flight.");
  }
  return output;
}
