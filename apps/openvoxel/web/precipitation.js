// A column of drops falls on the first exposed surface of each voxel stack.
// Surfaces include glass roofs, leaves and the visible water line. The grid
// moves in whole cells. Shared cells keep their original animation phase.
import { shared, waterline } from "./shaders.js";

const vertex = `#version 300 es
${shared}
layout(location=0) in vec4 site;
uniform float reach;
out vec2 uv;
flat out float opacity;
flat out float form;
const vec2 corners[6]=vec2[](vec2(-1,-1),vec2(1,-1),vec2(-1,1),
                             vec2(-1,1),vec2(1,-1),vec2(1,1));
void main(){
  gl_Position=vec4(2.,2.,2.,1.);
  uv=corners[gl_VertexID];
  opacity=0.;
  form=0.;
  float phase=site.w;
  float size=fract(phase*17.13);
  bool flake=fract(phase*39.37)<snow;
  float speed=flake?1.3+size*1.2:16.+size*7.;
  float y=eye.y-14.+mod(phase*28.-time*speed-eye.y+14.,28.);
  float h=y-site.y;
  if(h<(flake?0.:-speed*.18))return;

  vec3 p=vec3(site.x,y,site.z);
  float dist=length(p-eye);
  if(dist>reach||dist<.42)return;
  opacity=rain*smoothstep(.42,1.5,dist)*(1.-smoothstep(reach*.56,reach,dist));
  if(flake){
    // The drift stays within this column, even under a narrow eave.
    form=1.;
    float a=time*1.54+phase*150.;
    p.xz+=vec2(.23*sin(a),.18*cos(a*1.3));
    float radius=.022+size*.036;
    p+=(across*uv.x+above*uv.y)*radius;
    opacity*=.88*smoothstep(0.,.15,h);
  }else if(h<0.){
    // Each impact grows into a small expanding ring on the roof or lake.
    form=2.;
    float age=-h/(speed*.18);
    p.y=site.y+.016;
    p.xz+=uv*(.046+age*.21);
    opacity*=.49*(1.-age);
  }else{
    float extent=min(.16+.12*size,h);
    p+=across*uv.x*(.006+dist*.0015)+vec3(-.15,1.,.05)*uv.y*extent;
    opacity*=.33;
  }
  gl_Position=project(p);
}
`;

const fragment = `#version 300 es
precision highp float;
in vec2 uv;
flat in float opacity;
flat in float form;
uniform float daylight;
out vec4 color;
void main(){
  float alpha=opacity;
  if(form==2.){
    float width=clamp(fwidth(length(uv)),.09,.45);
    alpha*=1.-smoothstep(width*.25,width,abs(length(uv)-.72));
  }else if(form==1.){
    alpha*=1.-smoothstep(.82,1.03,abs(uv.x)+abs(uv.y));
  }else alpha*=(1.-abs(uv.x))*(.74-.25*uv.y);
  vec3 tint=mix(vec3(.60,.72,.91),vec3(.96,.99,1.),daylight);
  color=vec4(tint,alpha);
}
`;

export function precipitation(gl,pipeline) {
  const render=pipeline(gl,vertex,fragment);
  const array=gl.createVertexArray(), buffer=gl.createBuffer();
  const data=new Float32Array(27*27*5*4);
  gl.bindVertexArray(array);
  gl.bindBuffer(gl.ARRAY_BUFFER,buffer);
  gl.enableVertexAttribArray(0);
  gl.vertexAttribPointer(0,4,gl.FLOAT,false,0,0);
  gl.vertexAttribDivisor(0,1);
  gl.bindVertexArray(null);
  let px, pz, survey, radius, count;

  function update(roofs,x,z,r) {
    px=x; pz=z; survey=roofs; radius=r;
    let i=0;
    for(let v=z-r;v<=z+r;v++)for(let u=x-r;u<=x+r;u++){
      if(u<0||u>=144||v<0||v>=144)continue;
      const j=2*(v*144+u);
      const surface=roofs[j]===20?waterline:roofs[j+1]+1;
      for(let n=0;n<5;n++){
        let hash=Math.imul(j+n*53417+733,0x45d9f3b);
        hash=Math.imul(hash^(hash>>>16),0x45d9f3b);
        data[i++]=u+.27+(hash&255)*(.46/255);
        data[i++]=surface;
        data[i++]=v+.27+((hash>>>8)&255)*(.46/255);
        data[i++]=(hash>>>16)/65536;
      }
    }
    count=i/4;
    gl.bindBuffer(gl.ARRAY_BUFFER,buffer);
    gl.bufferData(gl.ARRAY_BUFFER,data.subarray(0,i),gl.DYNAMIC_DRAW);
  }
  return (uniforms,roofs,quality) => {
    const x=Math.floor(uniforms.eye[0]), z=Math.floor(uniforms.eye[2]);
    const r=quality===0?8:13;
    if(roofs!==survey||x!==px||z!==pz||r!==radius)update(roofs,x,z,r);
    gl.bindVertexArray(array);
    render({...uniforms,reach:r});
    gl.drawArraysInstanced(gl.TRIANGLES,0,6,count);
  };
}
