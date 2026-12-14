import { fullscreen, atmosphere, grid, vertex, depth, fragment } from "./shaders.js";

export const add = (a,b) => a.map((v,i)=>v+b[i]);
export const mul = (a,s) => a.map(v=>v*s);
const cross = ([a,b,c],[x,y,z]) => [b*z-c*y,c*x-a*z,a*y-b*x];
const dot = ([a,b,c],[x,y,z]) => a*x+b*y+c*z;
const unit = p => mul(p,1/Math.hypot(...p));

export function camera({ target, pitch, yaw, radius, fov }, aspect) {
  const s=Math.sin(yaw), c=Math.cos(yaw);
  const v=Math.sin(pitch), u=Math.cos(pitch);
  const across=[c,0,s], ahead=[s*u,-v,-c*u], above=[s*v,u,-c*v];
  const eye=add(target,mul(ahead,-radius));
  const zoom=1/Math.tan(fov*Math.PI/360);
  const lens=[zoom/aspect,zoom];
  function ray(x,y) {
    return unit(add(ahead,add(mul(across,x/lens[0]),mul(above,y/lens[1]))));
  }
  function screen(pos) {
    const delta = add(pos,mul(eye,-1));
    const z=dot(delta,ahead);
    return [dot(delta,across)*lens[0]/z,dot(delta,above)*lens[1]/z,z];
  }
  return { across,ahead,above,eye,lens,ray,screen };
}

const skies = [
  {zenith:[.13,.68,.96],horizon:[.79,.961,1.],water:[.12,.73,.83],
    shade:[.69,.74,.84],light:[.46,.41,.34],sun:[-.54,.87,.43]},
  {zenith:[.51,.48,.91],horizon:[1.,.813,.72],water:[.40,.46,.81],
    shade:[.71,.62,.76],light:[.61,.5,.35],sun:[-.61,.74,-.24]},
  {zenith:[.07,.58,.92],horizon:[1.,.954,.70],water:[.08,.66,.68],
    shade:[.63,.67,.83],light:[.55,.48,.31],sun:[.58,.98,.23]},
  {zenith:[.067,.103,.32],horizon:[.59,.48,.89],water:[.14,.20,.43],
    shade:[.58,.53,.8],light:[.62,.61,.5],sun:[-.4,.83,.63]}
];

function program(gl,vs,fs) {
  const prog=gl.createProgram();
  for (const [kind,source] of [[gl.VERTEX_SHADER,vs],[gl.FRAGMENT_SHADER,fs]]) {
    const shader=gl.createShader(kind);
    gl.shaderSource(shader,source);
    gl.compileShader(shader);
    if (!gl.getShaderParameter(shader,gl.COMPILE_STATUS)) throw Error(gl.getShaderInfoLog(shader));
    gl.attachShader(prog,shader);
    gl.deleteShader(shader);
  }
  gl.linkProgram(prog);
  if (!gl.getProgramParameter(prog,gl.LINK_STATUS)) throw Error(gl.getProgramInfoLog(prog));
  const uniforms=[];
  for (let i=0;i<gl.getProgramParameter(prog,gl.ACTIVE_UNIFORMS);i++) {
    const {name,type}=gl.getActiveUniform(prog,i);
    const method = type===gl.FLOAT ? "uniform1f" : type===gl.FLOAT_VEC2 ? "uniform2fv" :
      type===gl.FLOAT_VEC3 ? "uniform3fv" : "uniform1i";
    uniforms.push({name,method,slot:gl.getUniformLocation(prog,name)});
  }
  return values => {
    gl.useProgram(prog);
    for (const {name,method,slot} of uniforms) {
      if (values[name]===undefined) throw Error("Missing scene input "+name);
      gl[method](slot,values[name]);
    }
  };
}

function model(gl,staticMesh) {
  const vao=gl.createVertexArray(), buffer=gl.createBuffer();
  gl.bindVertexArray(vao);
  gl.bindBuffer(gl.ARRAY_BUFFER,buffer);
  gl.vertexAttribPointer(0,3,gl.FLOAT,false,20,0);
  gl.vertexAttribPointer(1,4,gl.BYTE,false,20,12);
  gl.vertexAttribPointer(2,4,gl.UNSIGNED_BYTE,true,20,16);
  for(let i=0;i<3;i++)gl.enableVertexAttribArray(i);
  let count=0, overlay=0;
  return {
    upload(data,firstOverlay) {
      gl.bindBuffer(gl.ARRAY_BUFFER,buffer);
      gl.bufferData(gl.ARRAY_BUFFER,data,staticMesh?gl.STATIC_DRAW:gl.STREAM_DRAW);
      count=data.length/20;
      overlay=firstOverlay??count;
    },
    draw(translucent=false) {
      const limit=translucent?count-overlay:overlay;
      if (!limit) return;
      gl.bindVertexArray(vao);
      gl.drawArrays(gl.TRIANGLES,translucent?overlay:0,limit);
    }
  };
}

function shadeMap(gl) {
  const framebuffer=gl.createFramebuffer(),texture=gl.createTexture();
  let width=0;
  return {
    bind(size) {
      gl.bindFramebuffer(gl.FRAMEBUFFER,framebuffer);
      gl.viewport(0,0,size,size);
      if (size===width) return;
      gl.bindTexture(gl.TEXTURE_2D,texture);
      gl.texImage2D(gl.TEXTURE_2D,0,gl.DEPTH_COMPONENT24,size,size,0,gl.DEPTH_COMPONENT,gl.UNSIGNED_INT,null);
      gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MIN_FILTER,gl.LINEAR);
      gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MAG_FILTER,gl.LINEAR);
      gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_S,gl.CLAMP_TO_EDGE);
      gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_T,gl.CLAMP_TO_EDGE);
      gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_COMPARE_MODE,gl.COMPARE_REF_TO_TEXTURE);
      gl.framebufferTexture2D(gl.FRAMEBUFFER,gl.DEPTH_ATTACHMENT,gl.TEXTURE_2D,texture,0);
      gl.drawBuffers([gl.NONE]); gl.readBuffer(gl.NONE);
      if (gl.checkFramebufferStatus(gl.FRAMEBUFFER)!==gl.FRAMEBUFFER_COMPLETE) {
        throw Error("Unable to reserve shadow texture.");
      }
      width=size;
    }
  };
}

export function renderView(canvas,engine) {
  const gl=canvas.getContext("webgl2",{alpha:false,antialias:true,powerPreference:"high-performance"});
  if(!gl) throw Error("Kiteyard needs WebGL 2. Check browser hardware acceleration.");
  const sky=program(gl,fullscreen,atmosphere), mesh=program(gl,vertex,fragment);
  // Separate the opaque shader from the dithered preview and replay.
  // This lets the driver reject obscured pixels before shading the yard.
  const opaque=program(gl,vertex,fragment.replace("#version 300 es","#version 300 es\n#define OPAQUE"));
  const shadow=program(gl,vertex,depth), floor=program(gl,fullscreen,grid);
  const models=[model(gl,true),model(gl,false)];
  const map=shadeMap(gl);
  engine.refresh();

  return (state,time,{ rig, quality=2, gridHeight=0, chart=false }={}) => {
    const {width,height}=canvas;
    const view=rig||{ target:[0,.7,20],yaw:0,pitch:.38,radius:10,fov:58 };
    const frame=camera(view,width/height);
    const lighting=skies[state.theme];
    const sun=unit(lighting.sun);
    const lightX=unit(cross([0,1,0],sun)),lightY=cross(sun,lightX);
    const scale=Math.max(12,view.radius*1.36);
    const uniforms={
      ...frame,...lighting,sun,lightX,lightY,scale,origin:view.target,pilot:state.feet,time,moon:state.theme===3?1:0,
      occlusion:0,overview:state.mode===2,editing:state.mode===2&&!chart,gridY:gridHeight,shadowPass:false,shadows:quality>0
    };
    engine.meshes(time,(i,data,overlay)=>models[i].upload(data,overlay));
    gl.disable(gl.BLEND);
    gl.enable(gl.DEPTH_TEST);
    gl.depthMask(true);
    map.bind([2,768,1536][quality]);
    gl.clear(gl.DEPTH_BUFFER_BIT);
    if(quality>0){
      shadow({...uniforms,shadowPass:true});
      for (const m of models)m.draw();
    }
    gl.bindFramebuffer(gl.FRAMEBUFFER,null);
    gl.viewport(0,0,width,height);
    gl.clearColor(...lighting.horizon,1);
    gl.clear(gl.COLOR_BUFFER_BIT|gl.DEPTH_BUFFER_BIT);
    opaque(uniforms);
    models[1].draw();
    gl.enable(gl.CULL_FACE);
    models[0].draw();
    gl.disable(gl.CULL_FACE);
    gl.depthFunc(gl.LEQUAL);
    gl.bindVertexArray(null);
    sky(uniforms);
    gl.drawArrays(gl.TRIANGLES,0,3);
    gl.depthFunc(gl.LESS);
    gl.enable(gl.BLEND);
    gl.blendFunc(gl.SRC_ALPHA,gl.ONE_MINUS_SRC_ALPHA);
    mesh(uniforms);
    models[1].draw(true);
    gl.bindVertexArray(null);
    if (state.mode===2&&!chart) {
      floor(uniforms);
      gl.drawArrays(gl.TRIANGLES,0,3);
    }
    return frame;
  };
}
