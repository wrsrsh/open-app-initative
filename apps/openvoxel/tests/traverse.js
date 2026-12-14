async ({width, height}) => {
  document.head.innerHTML = '<meta name="viewport" content="width=device-width, initial-scale=1">';
  document.body.style = "margin:0;overflow:hidden";
  document.body.innerHTML = '<canvas style="display:block"></canvas>';
  const canvas = document.querySelector("canvas");
  canvas.width = width;
  canvas.height = height;
  const [{ createEngine }, { renderView }] = await Promise.all([import("./engine.js"), import("./view.js")]);
  const engine = await createEngine();
  const gl = canvas.getContext("webgl2", {
    alpha: false, antialias: false, powerPreference: "high-performance"
  });
  // Count the bytes supplied to WebGL. Each chunk can replace a layer,
  // while the shared index tables are allocated once per renderer.
  const vertices = new Uint32Array(81 * 3);
  let current = -1, indexBytes = 0;
  const upload = gl.bufferData.bind(gl);
  gl.bufferData = (target, data, usage, ...args) => {
    if (target === gl.ELEMENT_ARRAY_BUFFER) indexBytes += data.byteLength;
    if (current >= 0 && target === gl.ARRAY_BUFFER) vertices[current] = data.byteLength;
    upload(target,data,usage,...args);
  };
  const render = renderView(canvas, engine);
  const debug = gl.getExtension("WEBGL_debug_renderer_info");
  const renderer = gl.getParameter(debug ? debug.UNMASKED_RENDERER_WEBGL : gl.RENDERER);
  const pixel = new Uint8Array(4);
  const nextFrame = () => new Promise(resolve => requestAnimationFrame(() => resolve(performance.now())));
  const round = value => Math.round(value * 1000) / 1000;
  const memory = () => ({
    wasm_linear_bytes: engine.memoryBytes(),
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
    mode: "Free build, flight off", seed: 7031, step_seconds: 0.15,
    quality: "High, 65° FOV, shadows, reflections at surface",
    controls: [
      "Frames 0–9 run north from camp with Shift+W.",
      "10–14 strafe north with Shift+A and look east and down. Place lanterns with V in slot 6.",
      "15–19 turn west, hold Shift+D and Q to dig out five planks.",
      "20–29 run off the jetty, swim and turn through six quarter turns with movement held north.",
      "30–59 hold Shift+W+Space to surface and cross the sandbar."
    ]
  });
  engine.start(output.seed, 1);
  engine.command(7, 5);
  engine.tick(.06, 0, 0, 0, 0, 0);
  let state = engine.state();
  const faces = Array.from({length:3}, () => new Uint32Array(81));
  const submitMesh = engine.mesh;
  let updated = 0, drawCalls = 0, triangles = 0;
  engine.mesh = submit => {
    updated = submitMesh((id, layer, data) => {
      faces[layer][id] = data.byteLength / 12;
      current = id * 3 + layer;
      submit(id, layer, data);
      current = -1;
    });
    return updated;
  };
  // Include every indexed terrain pass, including a second submission of the
  // same chunk for shadows or reflections. Exclude the full-screen sky.
  const draw = gl.drawElements.bind(gl);
  gl.drawElements = (mode, count, type, offset) => {
    drawCalls++;
    triangles += count / 3;
    draw(mode, count, type, offset);
  };
  function world() {
    const survey = engine.survey();
    let water = 0, elevationMin = Infinity, elevationMax = 0;
    for (let i = 0; i < survey.length; i += 2) {
      water += Number(survey[i] === 20);
      elevationMin = Math.min(elevationMin, survey[i+1]);
      elevationMax = Math.max(elevationMax, survey[i+1]);
    }
    const [solid, translucent, cutout] = faces.map(layer => layer.reduce((a,b) => a+b));
    const opaque = solid + cutout;
    const vertexBytes = vertices.reduce((a,b) => a + b, 0);
    return {
      columns: survey.length/2, water_surface_columns: water,
      surface_y: [elevationMin,elevationMax], resident_chunks: faces[0].length,
      opaque_quads: opaque, cutout_subset: cutout, translucent_quads: translucent,
      vertex_buffer_bytes: vertexBytes, index_table_bytes: indexBytes,
      terrain_buffer_bytes: vertexBytes + indexBytes,
      eye: [...state.eye].map(round), memory: memory()
    };
  }
  function advance(frame) {
    const place = frame >= 10 && frame < 15;
    const mine = frame >= 15 && frame < 20;
    const yaw = place ? Math.PI/2 : mine ? -Math.PI/2 :
      frame >= 23 && frame < 29 ? (frame-22)*Math.PI/2 : 0;
    const pitch = place || mine ? -1.01 : frame < 10 ? -.28 : -.135;
    const forward = Math.round(Math.cos(yaw)), right = -Math.round(Math.sin(yaw));
    const buttons = 4 | (mine ? 8 : 0) | (frame >= 30 ? 1 : 0);
    engine.tick(output.step_seconds, forward, right, buttons, yaw-state.yaw, pitch-state.pitch);
    if (place) engine.command(1, 0);
    state = engine.state();
  }
  function paint(frame) {
    render(state, (frame + output.warmup_frames) * output.step_seconds, {quality:2, fov:65});
    const submitted = performance.now();
    gl.readPixels(width >> 1, height >> 1, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, pixel);
    return submitted;
  }
  for (let i = -output.warmup_frames; i < 0; ++i) {
    await nextFrame();
    paint(i);
  }
  output.start = world();
  let start = await nextFrame();
  for (let i=0; i<60; ++i) {
    drawCalls = triangles = 0;
    const previous = state.revision;
    advance(i);
    const ticked = performance.now();
    const submitted = paint(i);
    const end = performance.now();
    const changed = previous !== state.revision;
    const row = {
      i, simulation: round(ticked-start), submit: round(submitted-ticked),
      readback: round(end-submitted), completed: round(end-start),
      eye: [...state.eye].map(round), yaw: round(state.yaw), pitch: round(state.pitch),
      swimming: state.swimming, revision: state.revision,
      edit: changed ? {operation: state.event === 2 ? "place" : "mine",
                       material_id: state.material, cell: [...state.changed]} : null,
      remeshed_chunks: updated, terrain_draws: drawCalls, submitted_triangles: triangles,
      ...memory()
    };
    if (gl.getError() !== gl.NO_ERROR || gl.isContextLost()) throw new Error("WebGL failure");
    const next = await nextFrame();
    row.frame_interval = round(next-start);
    output.frames.push(row);
    start = next;
  }
  const edited = output.frames.filter(f => f.edit);
  output.end = world();
  output.distance_north = round(output.start.eye[2] - output.end.eye[2]);
  output.changes = {placed: state.built, mined: state.mined, revision: state.revision};
  if (state.seed !== output.seed || state.built !== 5 || state.mined !== 5 ||
      new Set(edited.map(f => f.edit.cell.join())).size !== 10 ||
      !edited.every(f => f.remeshed_chunks > 0) || !output.frames.some(f => f.swimming) ||
      output.distance_north < 50 || !output.frames.every(f => f.submitted_triangles > 0)) {
    throw new Error("The measured route lost an edit, a draw, or its crossing.");
  }
  return output;
}
