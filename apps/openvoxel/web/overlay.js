// The placement overlay is independent of terrain depth. A blocked corner
// stays visible even when the obstruction itself is taller than the plan.
import { shared } from "./shaders.js";

const vertex = `#version 300 es
${shared}
uniform vec4 blocks[128];
uniform vec3 palette[22];
out vec2 uv;
flat out vec3 paint;
flat out float collision;
const vec3 X=vec3(1,0,0),Y=vec3(0,1,0),Z=vec3(0,0,1);
const vec3 U[6]=vec3[](-Z,Z,X,X,X,-X);
const vec3 V[6]=vec3[](Y,Y,-Z,Z,Y,Y);
const vec3 N[6]=vec3[](X,-X,Y,-Y,Z,-Z);
const vec2 face[6]=vec2[](vec2(0,0),vec2(1,0),vec2(0,1),vec2(0,1),vec2(1,0),vec2(1,1));
void main(){
  vec4 part=blocks[gl_VertexID/36];
  int side=(gl_VertexID/6)%6;
  uv=face[gl_VertexID%6];
  vec3 pos=part.xyz+.5+N[side]*.5+U[side]*(uv.x-.5)+V[side]*(uv.y-.5);
  float light=.79+dot(N[side],vec3(-.12,.28,.07));
  paint=palette[int(abs(part.w))]*light;
  collision=part.w<0.?1.:0.;
  gl_Position=project(pos);
}
`;

const fragment = `#version 300 es
precision highp float;
uniform bool ready;
in vec2 uv;
flat in vec3 paint;
flat in float collision;
out vec4 color;
void main(){
  vec3 tint=ready?vec3(.50,1.,.90):vec3(1.,.54,.35);
  float edge=max(abs(uv.x-.5),abs(uv.y-.5));
  float width=max(.013,fwidth(edge)*1.25);
  float rim=smoothstep(.5-width,.5,edge);
  vec3 rgb=mix(paint, tint,.18);
  if(collision>.5){
    float hatch=step(.5,fract((uv.x+uv.y)*4.));
    rgb=mix(vec3(.89,.21,.10),tint,hatch*.55);
  }
  color=vec4(mix(rgb,tint,rim),1.);
}
`;

export function projectOverlay(gl,pipeline) {
  const show=pipeline(gl,vertex,fragment);
  return (uniforms, plan) => {
    const count=plan.cells.length/4;
    if (!count) return;
    if (count>128) throw Error("Too many blocks in the plan");
    gl.clear(gl.DEPTH_BUFFER_BIT);
    gl.enable(gl.CULL_FACE);
    show({...uniforms, blocks:plan.cells, ready:plan.status===0});
    gl.drawArrays(gl.TRIANGLES,0,count*36);
    gl.disable(gl.CULL_FACE);
  };
}
