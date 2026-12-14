import { fauna } from "./animals.js";
import { precipitation } from "./precipitation.js";
import { beacons } from "./signals.js";
import { projectOverlay } from "./overlay.js";
import { colors } from "./engine.js";
import { skyVertex, skyFragment, landVertex, landFragment, depthFragment, waterline } from "./shaders.js";

function pipeline(gl, vs, fs) {
  const program = gl.createProgram();
  for (const [type, source] of [[gl.VERTEX_SHADER, vs], [gl.FRAGMENT_SHADER, fs]]) {
    const shader = gl.createShader(type);
    gl.shaderSource(shader, source);
    gl.compileShader(shader);
    if (!gl.getShaderParameter(shader, gl.COMPILE_STATUS)) {
      throw new Error(gl.getShaderInfoLog(shader));
    }
    gl.attachShader(program, shader);
    gl.deleteShader(shader);
  }
  gl.linkProgram(program);
  if (!gl.getProgramParameter(program, gl.LINK_STATUS)) throw new Error(gl.getProgramInfoLog(program));
  const vars = new Map();
  for (let i = 0; i < gl.getProgramParameter(program, gl.ACTIVE_UNIFORMS); i++) {
    const { type, name } = gl.getActiveUniform(program, i);
    vars.set(name.replace("[0]", ""), [gl.getUniformLocation(program, name), type]);
  }
  return uniforms => {
    gl.useProgram(program);
    for (const [name, [loc, type]] of vars) {
      const value = uniforms[name];
      if (value === undefined) throw new Error("Missing shader uniform " + name);
      switch (type) {
        case gl.FLOAT: gl.uniform1f(loc, value); break;
        case gl.FLOAT_VEC2: gl.uniform2fv(loc, value); break;
        case gl.FLOAT_VEC3: gl.uniform3fv(loc, value); break;
        case gl.FLOAT_VEC4: gl.uniform4fv(loc, value); break;
        case gl.FLOAT_MAT3: gl.uniformMatrix3fv(loc, false, value); break;
        default: gl.uniform1i(loc, value);
      }
    }
  };
}

function framebuffer(gl, depthOnly) {
  const handle = gl.createFramebuffer();
  const texture = gl.createTexture();
  const depth = depthOnly ? null : gl.createRenderbuffer();
  let width = 0, height = 0;
  function prepare(w, h) {
    gl.bindFramebuffer(gl.FRAMEBUFFER, handle);
    gl.viewport(0, 0, w, h);
    if (width === w && height === h) return;
    width = w;
    height = h;
    gl.bindTexture(gl.TEXTURE_2D, texture);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
    if (depthOnly) {
      gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_COMPARE_MODE, gl.COMPARE_REF_TO_TEXTURE);
      gl.texImage2D(gl.TEXTURE_2D, 0, gl.DEPTH_COMPONENT24, w, h, 0, gl.DEPTH_COMPONENT, gl.UNSIGNED_INT, null);
      gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.DEPTH_ATTACHMENT, gl.TEXTURE_2D, texture, 0);
      gl.drawBuffers([gl.NONE]);
      gl.readBuffer(gl.NONE);
    } else {
      gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA8, w, h, 0, gl.RGBA, gl.UNSIGNED_BYTE, null);
      gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, texture, 0);
      gl.bindRenderbuffer(gl.RENDERBUFFER, depth);
      gl.renderbufferStorage(gl.RENDERBUFFER, gl.DEPTH_COMPONENT24, w, h);
      gl.framebufferRenderbuffer(gl.FRAMEBUFFER, gl.DEPTH_ATTACHMENT, gl.RENDERBUFFER, depth);
    }
    if (gl.checkFramebufferStatus(gl.FRAMEBUFFER) !== gl.FRAMEBUFFER_COMPLETE) {
      throw new Error("The graphics device could not allocate a lighting surface.");
    }
    gl.bindTexture(gl.TEXTURE_2D, null);
  }
  return { prepare, texture };
}

// One indexed draw per visible chunk. Reusing a single index buffer avoids
// issuing a separate four-vertex instance for each face on software GPUs.
// WebGL 2 reserves the largest index for primitive restart. The first
// 16,383 quads fit in a 192 KiB table shared by every ordinary chunk.
// A dense player-built lattice can exceed that, so retain a wide fallback.
const shortLimit = 16383;
function quadIndices(gl) {
  const short = indexTable(gl, new Uint16Array(shortLimit * 6));
  // No layer needs more than six faces per occupied cell.
  let wide;
  return n => n <= shortLimit ? short :
    (wide ??= indexTable(gl, new Uint32Array(16 * 16 * 56 * 6 * 6)));
}

function indexTable(gl, data) {
  for (let i = 0; i < data.length / 6; i++) {
    const base = i * 4;
    const j = i * 6;
    data[j] = base;
    data[j+1] = data[j+4] = base + 1;
    data[j+2] = data[j+3] = base + 2;
    data[j+5] = base + 3;
  }
  const indices = gl.createBuffer();
  gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, indices);
  gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, data, gl.STATIC_DRAW);
  return indices;
}

// Each layer gets its own cell bounds while expanding the encoded faces.
// A dense forest and the two glass panes in it need very different bounds.
const emptyBounds = () => [Infinity,Infinity,Infinity,-Infinity,-Infinity,-Infinity];
function include(box,x,y,z) {
  box[0] = Math.min(box[0],x); box[3] = Math.max(box[3],x+1);
  box[1] = Math.min(box[1],y); box[4] = Math.max(box[4],y+1);
  box[2] = Math.min(box[2],z); box[5] = Math.max(box[5],z+1);
}

function clipPlanes({eye,across,above,ahead,lens}, rows, height) {
  const plane = (u,v,depth = 1) => {
    const [x,y,z] = ahead.map((n,i) => n*depth + across[i]*u + above[i]*v);
    const d = -(x*eye[0] + y*eye[1] + z*eye[2]);
    // Reflect the plane instead of transforming every box.
    return rows ? [x,-y,z,d+2*y*waterline] : [x,y,z,d];
  };
  const result = [plane(lens[0],0), plane(-lens[0],0),
    plane(0,lens[1],rows ? 1-2*rows[0]/height : 1),
    plane(0,-lens[1],rows ? 2*rows[1]/height-1 : 1)];
  if (rows) result.push([0,1,0,-waterline+.01]);
  return result;
}

function visible(box,planes) {
  // If even the farthest corner lies behind a clip plane, reject the box.
  // Leave a margin for float rounding at shared edges.
  for (const [x,y,z,d] of planes) {
    const maximum = x*box[x>0?3:0] + y*box[y>0?4:1] + z*box[z>0?5:2] + d;
    if (maximum < -.002) return false;
  }
  return true;
}

// With no camera roll, the reflection only needs the rows covered by water.
// Bound each patch by its projected corners. A patch crossing the eye plane
// extends to the lower edge (or upper, if viewing from below).
function waterRows(chunks,planes,{eye,ahead,above,lens},height) {
  let lo = Infinity, hi = -Infinity;
  const y = waterline - eye[1];
  for (const chunk of chunks) {
    const box = chunk.layers[1].waterBounds();
    if (!box || !visible(box,planes)) continue;
    for (let i = 0; i < 4; i++) {
      const x = box[i&1 ? 3 : 0] - eye[0], z = box[i&2 ? 5 : 2] - eye[2];
      const depth = ahead[0]*x + ahead[1]*y + ahead[2]*z;
      if (depth < .045) {
        if (y <= 0) lo = 0;
        if (y >= 0) hi = 1;
        continue;
      }
      const row = .5 + .5 * lens[1] * (above[0]*x + above[1]*y + above[2]*z) / depth;
      lo = Math.min(lo,row);
      hi = Math.max(hi,row);
    }
  }
  if (lo > hi || lo > 1.001 || hi < -.001) return null;
  // Two sine waves can move the sample by .008 of the mirror height.
  // Leave two extra rows for filtering and floating point error.
  return [Math.max(0, Math.floor((lo-.008)*height)-2),
          Math.min(height, Math.ceil((hi+.008)*height)+2)];
}

function geometry(gl, indices) {
  const array = gl.createVertexArray();
  const buffer = gl.createBuffer();
  let count = 0, box, lake;
  gl.bindVertexArray(array);
  gl.bindBuffer(gl.ARRAY_BUFFER, buffer);
  for (let i = 0; i < 2; i++) {
    gl.enableVertexAttribArray(i);
    gl.vertexAttribPointer(i, 4, gl.UNSIGNED_BYTE, false, 8, i * 4);
  }
  return {
    upload(bytes) {
      gl.bindBuffer(gl.ARRAY_BUFFER, buffer);
      count = bytes.length / 12;
      gl.bindVertexArray(array);
      gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, indices(count));
      box = emptyBounds();
      lake = null;
      const source = new Uint32Array(bytes.buffer, bytes.byteOffset, count * 3);
      const vertices = new Uint32Array(count * 8);
      let next = 0;
      for (let i = 0; i < source.length; i += 3) {
        const j = 4 * i;
        const x = bytes[j], y = bytes[j+1], z = bytes[j+2];
        include(box,x,y,z);
        if (bytes[j+4] === 20) include(lake ??= emptyBounds(),x,y,z);
        // A corner needs only its own ambient occlusion. Share the direction
        // byte with the two exposure bits and keep a full byte for that corner.
        const cell = source[i] | ((source[i+1] & 0x03000000) << 3);
        const shade = source[i+1] & 0x00ffffff;
        const corners = source[i+2];
        for (let shift = 0; shift < 32; shift += 8) {
          vertices[next++] = cell;
          vertices[next++] = shade | ((corners >>> shift) << 24);
        }
      }
      gl.bufferData(gl.ARRAY_BUFFER, vertices, gl.STATIC_DRAW);
    },
    waterBounds() { return lake; },
    paint(planes) {
      if (!count || (planes && !visible(box,planes))) return;
      gl.bindVertexArray(array);
      const type = count <= shortLimit ? gl.UNSIGNED_SHORT : gl.UNSIGNED_INT;
      gl.drawElements(gl.TRIANGLES, count * 6, type, 0);
    }
  };
}

const clamp = x => Math.min(1, Math.max(0, x));
const unit = v => v.map(x => x / Math.hypot(...v));
const blend = (a, b, t) => a.map((x, i) => x + t * (b[i] - x));
const cross = ([a, b, c], [x, y, z]) => [b * z - c * y, c * x - a * z, a * y - b * x];
const palette = colors.flatMap(hex => [1, 3, 5].map(i => parseInt(hex.slice(i, i + 2), 16) / 255));

function atmosphere(hour, clouds, snow) {
  const angle = (hour - 6) * Math.PI / 12;
  const height = Math.sin(angle);
  const daySun = unit([Math.cos(angle) * .57, height * .67, -.86]);
  const sun = height >= 0 ? daySun : [daySun[0], -daySun[1], daySun[2]];
  const daylight = clamp((height + .20) / .52);
  const dusk = clamp(1 - Math.abs(height - .13) * 1.72);
  const night = clamp(-height * 3.8);
  const skyLow = blend(blend([.165, .243, .385], [.94, .917, .769], daylight), [1, .633, .482], dusk * .81);
  const skyHigh = blend(blend([.025, .059, .156], [.262, .636, .86], daylight), [.49, .432, .667], dusk * .46);
  const shadowTone = blend([.18, .23, .38], [.61, .70, .85], daylight);
  const sunlight = blend([.17, .22, .32], blend([1.09, .72, .39], [.67, .56, .38], clamp(height)), daylight);
  const storm = blend([.055,.097,.18],[.37,.47,.58],daylight);
  const mist = blend([.27,.33,.45],[.83,.86,.91],daylight);
  return {
    daySun, sun, daylight, dusk:dusk*(1-.82*clouds), night, clouds, snow,
    skyHigh:blend(skyHigh,storm,clouds),
    skyLow:blend(skyLow,mist,clouds),
    shadowTone:blend(shadowTone,blend([.27,.31,.43],[.69,.75,.85],daylight),clouds),
    sunlight:sunlight.map(c=>c*(1-clouds*.72))
  };
}

function lightAxes(sun) {
  const right = unit([sun[2], 0, -sun[0]]);
  const up = cross(sun, right);
  return [0, 1, 2].flatMap(i => [right[i], up[i], -sun[i]]);
}

export function camera(state, width, height, fov = 65) {
  const s = Math.sin(state.yaw), c = Math.cos(state.yaw);
  const v = Math.sin(state.pitch), u = Math.cos(state.pitch);
  const cot = 1 / Math.tan(fov * Math.PI / 360);
  return {
    eye: state.eye, across: [c, 0, s], above: [-s * v, u, c * v],
    ahead: [s * u, v, -c * u], lens: [cot * height / width, cot]
  };
}

export function renderView(canvas, engine) {
  const gl = canvas.getContext("webgl2", { alpha: false, antialias: false, powerPreference: "high-performance" });
  if (!gl) throw new Error("Duskvale needs WebGL 2. Enable hardware acceleration or try another browser.");
  const sky = pipeline(gl, skyVertex, skyFragment);
  const land = pipeline(gl, landVertex, landFragment);
  // No discard on the solid pass, so hidden surfaces can skip fragment work.
  const solids = pipeline(gl, landVertex,
    landFragment.replace("#version 300 es", "#version 300 es\n#define SOLID"));
  const depth = pipeline(gl, landVertex, depthFragment);
  const signals = beacons(gl, pipeline);
  const animals = fauna(gl,pipeline);
  const sunMap = framebuffer(gl, true);
  const mirror = framebuffer(gl, false);
  const empty = gl.createTexture();
  gl.bindTexture(gl.TEXTURE_2D, empty);
  gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, 1, 1, 0, gl.RGBA, gl.UNSIGNED_BYTE, null);
  const indices = quadIndices(gl);
  const chunks = Array.from({ length: 81 }, (_, i) => ({
    x: i % 9 * 16 + 8, z: Math.floor(i / 9) * 16 + 8,
    layers: Array.from({ length: 3 }, () => geometry(gl, indices)), distance: 0
  }));
  let shadowHour = -1, axes, hadShadows = false, overlay, shower, roofs;

  return function render(state, time, { quality = 2, fov = 65, hideAim = false, cull = true, plan = null } = {}) {
    const w = canvas.width, h = canvas.height;
    const changed = engine.mesh((id, layer, bytes) => chunks[id].layers[layer].upload(bytes));
    animals.upload(engine.animals());
    const cameraView = camera(state, w, h, fov);
    const snow = clamp((state.eye[1] - state.snowline)*.5 + .5);
    const light = atmosphere(state.hour, state.clouds, snow);
    if (changed) roofs = null;
    const shadows = quality > 0;
    const planes = cull ? clipPlanes(cameraView) : null;
    const mirrorWidth = Math.ceil(w*.52), mirrorHeight = Math.ceil(h*.52);
    const rows = quality > 1 && !state.underwater &&
      (cull ? waterRows(chunks,planes,cameraView,mirrorHeight) : [0,mirrorHeight]);
    const reflections = !!rows;
    const uniforms = {
      ...cameraView, ...light, time, shadows, reflections, shadowPass: false, reflected: false,
      submerged: state.underwater, focus: hideAim ? [-1,-1,-1] : state.focus,
      progress: state.progress, lights: state.lights, depthMap: 0, mirror: 1,
      viewport: [w,h], palette, lit: state.signals, rain:state.rain, snowline:state.snowline,
      markers: state.signals ? state.sites.flatMap(p => [...p]) : null
    };

    gl.enable(gl.DEPTH_TEST);
    gl.depthMask(true);
    gl.disable(gl.BLEND);
    gl.activeTexture(gl.TEXTURE0);
    if (changed || shadowHour < 0 || Math.abs(shadowHour - state.hour) > .040 || shadows !== hadShadows) {
      axes = lightAxes(light.sun);
      hadShadows = shadows;
      shadowHour = state.hour;
      const size = shadows ? 2048 : 2;
      sunMap.prepare(size, size);
      gl.clear(gl.DEPTH_BUFFER_BIT);
      if (shadows) {
        depth({ ...uniforms, sunFrame: axes, shadowPass: true });
        for (const chunk of chunks) chunk.layers[0].paint();
      }
    }
    uniforms.sunFrame = axes;
    gl.bindTexture(gl.TEXTURE_2D, sunMap.texture);
    gl.activeTexture(gl.TEXTURE1);
    const ordered = chunks.slice();
    for (const chunk of ordered) {
      const dx = chunk.x - state.eye[0], dz = chunk.z - state.eye[2];
      chunk.distance = dx * dx + dz * dz;
    }
    ordered.sort((a,b) => a.distance - b.distance);

    function opaque(planes) {
      gl.clear(gl.DEPTH_BUFFER_BIT);
      gl.enable(gl.CULL_FACE);
      gl.frontFace(uniforms.reflected ? gl.CW : gl.CCW);
      (uniforms.reflected ? land : solids)(uniforms);
      for (const chunk of ordered) chunk.layers[0].paint(planes);
      gl.disable(gl.CULL_FACE);
      gl.frontFace(gl.CCW);
      if (!uniforms.reflected) land(uniforms);
      for (const chunk of ordered) chunk.layers[2].paint(planes);
      animals.paint(uniforms);
      // The backdrop is at the far plane. Let the terrain's depth buffer
      // reject hidden sky fragments before evaluating stars and clouds.
      gl.depthFunc(gl.LEQUAL);
      gl.bindVertexArray(null);
      sky(uniforms);
      gl.drawArrays(gl.TRIANGLES, 0, 3);
      gl.depthFunc(gl.LESS);
      signals(uniforms);
    }
    if (reflections) {
      mirror.prepare(mirrorWidth, mirrorHeight);
      gl.bindTexture(gl.TEXTURE_2D, empty);
      uniforms.reflected = true;
      if (cull) {
        gl.enable(gl.SCISSOR_TEST);
        gl.scissor(0,rows[0],mirrorWidth,rows[1]-rows[0]);
      }
      opaque(cull ? clipPlanes(cameraView,rows,mirrorHeight) : null);
      gl.disable(gl.SCISSOR_TEST);
      uniforms.reflected = false;
    }
    gl.bindTexture(gl.TEXTURE_2D, reflections ? mirror.texture : empty);
    gl.bindFramebuffer(gl.FRAMEBUFFER, null);
    gl.viewport(0, 0, w, h);
    opaque(planes);
    land(uniforms);
    gl.enable(gl.BLEND);
    gl.blendFunc(gl.SRC_ALPHA, gl.ONE_MINUS_SRC_ALPHA);
    gl.depthMask(false);
    for (let i = ordered.length - 1; i >= 0; i--) ordered[i].layers[1].paint(planes);
    if (state.rain > 0 && !state.underwater) {
      shower ??= precipitation(gl,pipeline);
      roofs ??= engine.survey();
      shower(uniforms,roofs,quality);
    }
    gl.depthMask(true);
    gl.disable(gl.BLEND);
    gl.bindVertexArray(null);
    if (plan) {
      overlay ??= projectOverlay(gl, pipeline);
      overlay(uniforms, plan);
    }
  };
}
