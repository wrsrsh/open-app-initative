// Fourteen camera-facing quads per tower. Draw the column, its cap and
// drifting embers against terrain depth before drawing glass and water.
import { shared } from "./shaders.js";

const pieces = 14;
const vertex = `#version 300 es
${shared}
uniform vec3 markers[3];
uniform int lit;
out vec2 uv;
out float fade;
flat out int part;
const vec2 corners[6]=vec2[](vec2(-1,-1),vec2(1,-1),vec2(-1,1),
                              vec2(-1,1),vec2(1,-1),vec2(1,1));
const vec3 Y=vec3(0,1,0);

void main(){
  int quad=gl_VertexID/6;
  int tower=quad/${pieces};
  part=quad%${pieces};
  uv=corners[gl_VertexID%6];
  fade=0.;
  if((lit & (1<<tower))==0){
    gl_Position=vec4(2.,2.,2.,1.);
    return;
  }
  vec3 roof=markers[tower]+Y*9.5;
  vec3 up=reflected ? above*vec3(1,-1,1) : above;
  vec3 span=across*uv.x+up*uv.y;
  float phase=time*1.45+float(tower)*2.;
  float height=12.+.22*sin(phase);
  float range=length(roof-eye);
  float scale=clamp(range*.016,.93,1.8);
  fade=smoothstep(1.,5.,range);
  vec3 point;
  if(part==0){
    point=roof+Y*((uv.y+1.)*.5*height)+across*uv.x*1.25*scale;
  }else if(part==1){
    point=roof+Y*height+span*2.7*scale;
  }else{
    float id=float(part);
    float arc=id*7.9-time*1.08;
    float t=fract(id*.347+time*.19);
    float radius=(.19+1.23*t)*scale;
    vec3 ember=vec3(sin(arc)*radius,t*height,cos(arc)*radius);
    fade*=sin(3.14159*t);
    point=roof+ember+span*(.075+.033*sin(phase+id*5.))*scale;
  }
  gl_Position=project(point);
}
`;

const fragment = `#version 300 es
precision highp float;
precision highp int;
in vec2 uv;
in float fade;
flat in int part;
out vec4 color;
void main(){
  const vec3 center=vec3(1.,.99,.72);
  const vec3 gold=vec3(1.,.62,.12);
  vec2 r=abs(uv);
  float alpha=0., core=0.;
  if(part==0){
    float d=r.x*(1.+uv.y*.35);
    core=1.-smoothstep(.04,.14,d);
    alpha=(.55*core+.51*pow(max(1.-d,0.),3.))*(.9-.23*uv.y);
  }else if(part==1){
    // A diamond above the roof, matching the compass and map.
    float d=r.x+r.y;
    float aa=min(.08,fwidth(d)*.54);
    float ring=1.-smoothstep(.046-aa,.046+aa,abs(d-.39));
    float dotLight=1.-smoothstep(.19-aa,.19+aa,d);
    float glint=1.-smoothstep(.005,.04,min(r.x,r.y));
    core=max(dotLight,ring*.62);
    alpha=max(ring,dotLight)+(.7+.51*glint)*pow(max(1.-length(r),0.),3.);
  }else{
    core=1.;
    alpha=1.-smoothstep(.84,1.,r.x+r.y);
  }
  color=vec4(mix(gold,center,core),clamp(alpha,0.,1.)*fade);
}
`;

export function beacons(gl, pipeline) {
  const use = pipeline(gl, vertex, fragment);
  return uniforms => {
    if (!uniforms.lit || uniforms.submerged) return;
    use(uniforms);
    gl.enable(gl.BLEND);
    gl.blendFunc(gl.SRC_ALPHA, gl.ONE_MINUS_SRC_ALPHA);
    gl.depthMask(false);
    gl.drawArrays(gl.TRIANGLES, 0, 3 * pieces * 6);
    gl.depthMask(true);
    gl.disable(gl.BLEND);
  };
}
