import { shared } from "./shaders.js";

// Rust sends the three oriented half-edges of each moving piece. Expanding
// the six faces on the GPU keeps the whole cast in a single draw per view.
const vertex = `#version 300 es
${shared}
layout(location=0) in vec4 origin;
layout(location=1) in vec4 side;
layout(location=2) in vec4 up;
layout(location=3) in vec4 forward;
out vec3 tint;
out float level;
out vec2 contact;
flat out float shade;
const vec2 corners[6] = vec2[6](
  vec2(-1,-1),vec2(1,-1),vec2(1,1),vec2(-1,-1),vec2(1,1),vec2(-1,1)
);

void main() {
  int face = gl_VertexID / 6;
  float sense = face < 3 ? -1. : 1.;
  mat3 edges = mat3(side.xyz,up.xyz,forward.xyz);
  int axis = face % 3;
  vec3 offset = edges[axis]*sense;
  vec2 xy = corners[gl_VertexID % 6];
  vec3 p = origin.xyz + offset + edges[(axis+1)%3]*xy.x + edges[(axis+2)%3]*xy.y;
  level = p.y;
  contact = xy;
  shade = -forward.w;
  gl_Position = project(p);
  if(shade>0.) {
    if(face!=4) gl_Position=vec4(2.,2.,2.,1.);
    tint=vec3(origin.w,side.w,up.w);
    return;
  }
  vec3 N=normalize(offset);
  vec3 base=vec3(origin.w,side.w,up.w);
  vec3 d=p-eye;
  float distanceToEye=max(length(d),.001);
  vec3 ray=d/distanceToEye;
  float ambient=.83+.19*N.y;
  vec3 light=shadowTone*ambient+sunlight*max(0.,dot(sun,N))*.83;
  // Reflect skylight back into faces at close range.
  light+=vec3(.25,.2,.13)*max(0.,-dot(ray,N))*(1.-smoothstep(9.,24.,distanceToEye));
  tint=base*mix(light,vec3(1.55,1.43,1.26),forward.w);
  tint=mix(tint,horizon(ray),smoothstep(20.,94.,distanceToEye)*.9);
  if(submerged) tint=mix(tint*vec3(.56,.87,.92),waterFog(),smoothstep(.4,17.,distanceToEye));
}
`;
const fragment = `#version 300 es
${shared}
in vec3 tint;
in float level;
in vec2 contact;
flat in float shade;
out vec4 color;
void main() {
  if(reflected && level<waterline-.01) discard;
  if(shade>0.){
    float r=dot(contact,contact);
    if(r>=1.) discard;
    color=vec4(tint,shade*(1.-smoothstep(.16,1.,r)));
  } else color=vec4(tint,1.);
}
`;

export function fauna(gl,pipeline) {
  const render=pipeline(gl,vertex,fragment);
  const array=gl.createVertexArray(), buffer=gl.createBuffer();
  gl.bindVertexArray(array);
  gl.bindBuffer(gl.ARRAY_BUFFER,buffer);
  for (let slot=0;slot<4;slot++) {
    gl.enableVertexAttribArray(slot);
    gl.vertexAttribPointer(slot,4,gl.FLOAT,false,64,slot*16);
    gl.vertexAttribDivisor(slot,1);
  }
  gl.bindVertexArray(null);
  let count=0;
  return {
    upload(data) {
      count=data.length/16;
      if (!count) return;
      gl.bindBuffer(gl.ARRAY_BUFFER,buffer);
      gl.bufferData(gl.ARRAY_BUFFER,data,gl.DYNAMIC_DRAW);
    },
    paint(uniforms) {
      if (!count) return;
      render(uniforms);
      gl.bindVertexArray(array);
      gl.enable(gl.BLEND);
      gl.blendFunc(gl.SRC_ALPHA,gl.ONE_MINUS_SRC_ALPHA);
      gl.drawArraysInstanced(gl.TRIANGLES,0,36,count);
      gl.disable(gl.BLEND);
    }
  };
}
