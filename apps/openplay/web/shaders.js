const shared = `
precision highp float;
precision highp int;
uniform vec3 eye, ahead, across, above, sun;
uniform vec2 lens;
uniform vec3 horizon, zenith, water, shade, light;
uniform vec3 origin, lightX, lightY;
uniform float scale, time, moon, gridY;
vec4 clipAt(vec3 world){
  vec3 v=world-eye;
  float z=dot(v,ahead);
  return vec4(dot(v,across)*lens.x,dot(v,above)*lens.y,1.00234*z-.70082,z);
}
vec3 lightAt(vec3 world){
  vec3 v=world-origin;
  return vec3(dot(v,lightX)/scale,dot(v,lightY)/scale,-dot(v,sun)/82.);
}
float hash(vec2 p) {
  vec3 q=fract(vec3(p.xyx)*vec3(.1231,.1335,.1073));
  q+=dot(q,q.yzx+13.43);
  return fract((q.x+q.z)*q.y);
}
`;

export const fullscreen = `#version 300 es
out vec2 plane;
void main(){
  plane=vec2(gl_VertexID==1?3.:-1.,gl_VertexID==2?3.:-1.);
  gl_Position=vec4(plane,1.,1.);
}
`;

export const atmosphere = `#version 300 es
${shared}
in vec2 plane;
out vec4 pixel;
void main(){
  vec3 ray=normalize(ahead+across*plane.x/lens.x+above*plane.y/lens.y);
  vec3 rgb=mix(horizon,zenith,smoothstep(-.09,.6,ray.y));
  vec3 orb=normalize(vec3(.55,.33,-1.));
  float r=distance(ray,orb);
  rgb+=vec3(1.,.78,.38)*(.33*exp(-r*5.)+.31*exp(-r*21.));
  rgb=mix(rgb,vec3(1.,.995,.86),1.-smoothstep(.075,.079,r));
  if(moon>.5 && ray.y>0.) {
    vec2 p=ray.xz/(.32+ray.y)*85.;
    rgb+=step(.986,hash(floor(p)))*(1.-smoothstep(.03,.24,length(fract(p)-.5)))*.62;
  }
  if(ray.y<-.0001) {
    float t=(-19.07-eye.y)/ray.y;
    vec3 pos=eye+ray*t;
    vec2 q=pos.xz;
    vec2 tile=floor(q*vec2(.42,2.9));
    float d=hash(tile);
    float ripple=sin(q.x*.16+q.y*.23+time*.65)+sin(q.y*.3-q.x*.39+time*.42);
    float streak=abs(fract(q.y*2.9)-.5)<.093 && abs(fract(q.x*.42)-.5)<.20 && d>.77 ?
        smoothstep(-.6,.9,sin(time+d*106.)):0.;
    vec3 sea=water+vec3(.014,.015,.012)*ripple+vec3(.28,.25,.23)*streak;
    sea=mix(sea,horizon,1.-exp(-t*.008));
    rgb=mix(rgb,sea,smoothstep(.01,.15,-ray.y));
  }
  pixel=vec4(rgb,1.);
}
`;

export const grid = `#version 300 es
${shared}
in vec2 plane;
out vec4 pixel;
float lines(vec2 p){
  vec2 deriv=max(fwidth(p),vec2(.00001));
  vec2 dist=abs(fract(p-.5)-.5)/deriv;
  return 1.-smoothstep(.18,.87,min(dist.x,dist.y));
}
void main(){
  vec3 ray=normalize(ahead+across*plane.x/lens.x+above*plane.y/lens.y);
  if(ray.y>=-.0001)discard;
  float d=(gridY-.045-eye.y)/ray.y;
  vec3 p=eye+ray*d;
  if(d<0.||any(greaterThan(abs(p.xz),vec2(74.))))discard;
  vec4 clip=clipAt(p);
  gl_FragDepth=.5+.5*clip.z/clip.w;
  float faint=lines(p.xz);
  float major=lines(p.xz/5.);
  float axis=min(abs(p.x),abs(p.z));
  vec3 base=mix(vec3(.94,.97,1.),vec3(.14,.26,.54),max(faint*.42,major*.63));
  float opacity=.15+max(faint*.35,major*.51);
  if(axis<.055){base=vec3(.14,.43,.97);opacity=.65;}
  pixel=vec4(base,opacity*(1.-smoothstep(48.,105.,distance(origin,p))));
}
`;

export const vertex = `#version 300 es
${shared}
layout(location=0) in vec3 pos;
layout(location=1) in vec4 normalStyle;
layout(location=2) in vec4 color;
uniform bool shadowPass, overview;
out vec3 world, normal, paint;
flat out int style;
void main(){
  world=pos;
  normal=normalStyle.xyz/127.;
  style=int(normalStyle.w);
  paint=color.rgb;
  // Clouds can pass between an overhead camera and the placement grid.
  // Leave them out of the editor and lab, including the shadow pass.
  if((shadowPass&&style>=2)||(overview&&style==2))gl_Position=vec4(3.,3.,3.,1.);
  else gl_Position=shadowPass?vec4(lightAt(pos),1.):clipAt(pos);
}
`;
export const depth = `#version 300 es
precision highp float;
void main(){}
`;

export const fragment = `#version 300 es
${shared}
precision highp sampler2DShadow;
uniform sampler2DShadow occlusion;
uniform bool shadows, editing;
uniform vec3 pilot;
in vec3 world,normal,paint;
flat in int style;
out vec4 pixel;
float visibility(vec3 n){
  if(!shadows)return 1.;
  vec3 st=lightAt(world+n*min(.095,scale*.0016))*.5+.5;
  float fade=smoothstep(.425,.491,max(abs(st.x-.5),abs(st.y-.5)));
  if(fade>=1.)return 1.;
  st.z-=.00024;
  vec2 pixelSize=vec2(.6)/vec2(textureSize(occlusion,0));
  float lit=.25*(texture(occlusion,st+vec3(pixelSize,0.))+
                  texture(occlusion,st-vec3(pixelSize,0.))+
                  texture(occlusion,st+vec3(pixelSize.x,-pixelSize.y,0.))+
                  texture(occlusion,st+vec3(-pixelSize.x,pixelSize.y,0.)));
  return mix(lit,1.,fade);
}
void main(){
  vec3 N=normalize(normal);
  vec3 toEye=eye-world;
  float d=length(toEye);
  float fog=1.-exp(-pow(max(d-5.,0.)*.012,1.54));
  if(style==2){
    vec3 cloud=mix(horizon*.82,mix(vec3(1.),horizon,.14),clamp(.65+N.y*.6,0.,1.)*(1.-moon*.67));
    pixel=vec4(mix(cloud,horizon,fog*.975),1.);
    return;
  }
  if(editing)fog*=.20;
  vec3 V=normalize(toEye);
  float diffuse=max(0.,dot(sun,N));
  float lit=diffuse>.01?visibility(N):0.;
  vec3 soft=shade*(.76+.126*N.y);
  float gloss=max(0.,dot(normalize(sun+V),N));
  float rim=pow(1.-max(dot(V,N),0.),3.);
  vec3 c=paint*(soft+light*diffuse*lit*.83);
  if(style==6 && N.y>.82){
    vec2 p=fract(world.xz*2.)-.5;
    float speck=1.-smoothstep(.042,.082,length(p));
    float slat=abs(fract(world.z*.8)-.5);
    c*=1.-.082*speck-.042*smoothstep(.479,.5,slat);
  }
  c+=light*(pow(gloss,26.)*.18*lit+.082*rim);
  c+=max(.0,-N.y)*vec3(.019,.039,.066);
  if(style==1)c=mix(c,paint*1.18,.81);
  float opacity=1.;
#ifndef OPAQUE
  if(style==4){
    if(editing){
      if(mod(floor(gl_FragCoord.x*.5)+floor(gl_FragCoord.y*.5),2.)>.5)discard;
      c=mix(c,paint,.63);
    } else {
      // Fade out a trailing ghost where it would cover the live pilot.
      vec3 aim=pilot+vec3(0.,.94,0.)-eye;
      float reach=max(.01,length(aim));
      vec3 axis=aim/reach;
      float depth=dot(-toEye,axis);
      float clearance=length(toEye+axis*depth)*reach/max(.01,depth);
      // A large silhouette close to the camera could also hide the next deck.
      float visible=depth>=reach?1.:
          smoothstep(.25,.85,depth/reach)*smoothstep(.84,1.56,clearance);
      if(visible<.01)discard;
      c=mix(mix(c,paint,.48),vec3(.64,.93,1.),.15+.47*rim);
      opacity=visible*(.46+.26*rim);
    }
  }
  if(style==5){c=vec3(.055,.074,.225);opacity=.34;}
#endif
  c=mix(c,horizon,fog*.975);
  pixel=vec4(c,opacity);
}
`;
