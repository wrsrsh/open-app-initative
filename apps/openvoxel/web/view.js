import { colors } from "./engine.js";
import { skyVertex, skyFragment, landVertex, landFragment, depthFragment } from "./shaders.js";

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
function quadIndices(gl) {
  const data = new Uint32Array(16 * 16 * 56 * 8 * 6);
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

function geometry(gl, indices) {
  const array = gl.createVertexArray();
  const buffer = gl.createBuffer();
  let count = 0;
  gl.bindVertexArray(array);
  gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, indices);
  gl.bindBuffer(gl.ARRAY_BUFFER, buffer);
  for (let i = 0; i < 3; i++) {
    gl.enableVertexAttribArray(i);
    gl.vertexAttribPointer(i, 4, gl.UNSIGNED_BYTE, false, 12, i * 4);

  }
  return {
    upload(bytes) {
      gl.bindBuffer(gl.ARRAY_BUFFER, buffer);
      count = bytes.length / 12;
      const source = new Uint32Array(bytes.buffer, bytes.byteOffset, count * 3);
      const vertices = new Uint32Array(count * 12);
      for (let i = 0; i < source.length; i += 3) {
        const j = 4 * i;
        for (let k = 0; k < 12; k += 3) {
          vertices[j + k] = source[i];
          vertices[j + k + 1] = source[i+1];
          vertices[j + k + 2] = source[i+2];
        }
      }
      gl.bufferData(gl.ARRAY_BUFFER, vertices, gl.STATIC_DRAW);
    },
    paint() {
      if (!count) return;
      gl.bindVertexArray(array);
      gl.drawElements(gl.TRIANGLES, count * 6, gl.UNSIGNED_INT, 0);
    }
  };
}

const clamp = x => Math.min(1, Math.max(0, x));
const unit = v => v.map(x => x / Math.hypot(...v));
const blend = (a, b, t) => a.map((x, i) => x + t * (b[i] - x));
const cross = ([a, b, c], [x, y, z]) => [b * z - c * y, c * x - a * z, a * y - b * x];
const palette = colors.flatMap(hex => [1, 3, 5].map(i => parseInt(hex.slice(i, i + 2), 16) / 255));

function atmosphere(hour) {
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
  return { daySun, sun, daylight, dusk, night, skyHigh, skyLow, shadowTone, sunlight };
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
  let shadowHour = -1, axes, hadShadows = false;

  return function render(state, time, { quality = 2, fov = 65, hideAim = false } = {}) {
    const w = canvas.width, h = canvas.height;
    const changed = engine.mesh((id, layer, bytes) => chunks[id].layers[layer].upload(bytes));
    const cameraView = camera(state, w, h, fov);
    const light = atmosphere(state.hour);
    const shadows = quality > 0;
    const reflections = quality > 1 && !state.underwater;
    const uniforms = {
      ...cameraView, ...light, time, shadows, reflections, shadowPass: false, reflected: false,
      submerged: state.underwater, focus: hideAim ? [-1,-1,-1] : state.focus,
      progress: state.progress, lights: state.lights, depthMap: 0, mirror: 1,
      viewport: [w,h], palette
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
    const chunksVisible = [];
    for (const chunk of chunks) {
      const dx = chunk.x - state.eye[0], dz = chunk.z - state.eye[2];
      chunk.distance = dx * dx + dz * dz;
      const side = Math.abs(dx * cameraView.across[0] + dz * cameraView.across[2]);
      const forward = dx * cameraView.ahead[0] + dz * cameraView.ahead[2];
      if (forward + 23 + Math.abs(cameraView.ahead[1]) * 58 >= (side - 12) * cameraView.lens[0]) {
        chunksVisible.push(chunk);
      }
    }
    chunksVisible.sort((a,b) => a.distance - b.distance);

    function opaque() {
      gl.clear(gl.DEPTH_BUFFER_BIT);
      gl.enable(gl.CULL_FACE);
      gl.frontFace(uniforms.reflected ? gl.CW : gl.CCW);
      (uniforms.reflected ? land : solids)(uniforms);
      for (const chunk of chunksVisible) chunk.layers[0].paint();
      gl.disable(gl.CULL_FACE);
      gl.frontFace(gl.CCW);
      if (!uniforms.reflected) land(uniforms);
      for (const chunk of chunksVisible) chunk.layers[2].paint();
      // The backdrop is at the far plane. Let the terrain's depth buffer
      // reject hidden sky fragments before evaluating stars and clouds.
      gl.depthFunc(gl.LEQUAL);
      gl.bindVertexArray(null);
      sky(uniforms);
      gl.drawArrays(gl.TRIANGLES, 0, 3);
      gl.depthFunc(gl.LESS);
    }
    if (reflections) {
      mirror.prepare(Math.ceil(w*.52), Math.ceil(h*.52));
      gl.bindTexture(gl.TEXTURE_2D, empty);
      uniforms.reflected = true;
      opaque();
      uniforms.reflected = false;
    }
    gl.bindTexture(gl.TEXTURE_2D, reflections ? mirror.texture : empty);
    gl.bindFramebuffer(gl.FRAMEBUFFER, null);
    gl.viewport(0, 0, w, h);
    opaque();
    land(uniforms);
    gl.enable(gl.BLEND);
    gl.blendFunc(gl.SRC_ALPHA, gl.ONE_MINUS_SRC_ALPHA);
    gl.depthMask(false);
    for (let i = chunksVisible.length - 1; i >= 0; i--) chunksVisible[i].layers[1].paint();
    gl.depthMask(true);
    gl.disable(gl.BLEND);
    gl.bindVertexArray(null);
  };
}
