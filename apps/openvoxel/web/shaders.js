// +Y is up. Camera space looks along positive depth, including the mirrored pass.
export const waterline = 11.9;
export const shared = `
precision highp float;
precision highp int;
uniform vec3 eye, across, above, ahead, sun, daySun;
uniform vec2 lens;
uniform vec3 skyHigh, skyLow, sunlight, shadowTone;
uniform float time, daylight, dusk, night, clouds, rain, snow, snowline;
uniform bool reflected, submerged, shadowPass;
uniform mat3 sunFrame;
const float waterline = ${waterline};

vec4 project(vec3 world) {
  if (reflected) world.y = 2.0 * waterline - world.y;
  vec3 d = world - eye;
  float z = dot(d,ahead);
  return vec4(vec2(dot(d,across), dot(d,above)) * lens, z*1.00041 - 0.09002, z);
}
vec3 lightPosition(vec3 p) {
  return sunFrame * (p - vec3(72.,20.,72.)) / 109.;
}
float hash(vec2 p) {
  vec3 q = fract(vec3(p.xyx)*vec3(.1031,.11369,.13787));
  q += dot(q,q.yzx + 19.19);
  return fract((q.x + q.y)*q.z);
}
vec3 waterFog() {
  return mix(vec3(.023,.088,.157),vec3(.055,.35,.40),daylight);
}
vec3 horizon(vec3 ray) {
  float rim = max(0.,dot(ray,daySun));
  vec3 value = mix(skyLow,skyHigh, smoothstep(-.1,.68,ray.y));
  value += vec3(1.,.52,.24)*dusk*pow(rim,5.)*.35;
  return value;
}
`;

export const skyVertex = `#version 300 es
out vec2 ndc;
void main() {
  ndc = vec2(gl_VertexID==1?3.:-1.,gl_VertexID==2?3.:-1.);
  gl_Position = vec4(ndc,1.,1.);
}
`;

export const skyFragment = `#version 300 es
${shared}
in vec2 ndc;
out vec4 color;

uniform int lit;

// Once all three towers shine, two folds of light rise in the northern sky.
vec3 northernLights(vec3 ray){
  float facing=smoothstep(-.18,.48,-ray.z);
  float x=ray.x*3.82;
  float t=time*.19;
  float phase=x+.17*sin(x*2.4+t)+t*.42;
  float fold=.34+.087*sin(phase*2.6)+.042*cos(phase*4.6-t);
  float h=ray.y-fold;
  float bands=.81+.11*sin(phase*22.)+.08*sin(phase*77.);
  float low=smoothstep(-.027,.028,h)*(1.-smoothstep(-.03,.31,h));
  float high=smoothstep(-.01,.021,h-.16)*(1.-smoothstep(.16,.44,h));
  vec3 hue=mix(vec3(.10,.59,.42),vec3(.19,.22,.58),smoothstep(.01,.24,h));
  return (hue*low+vec3(.19,.17,.52)*high)*facing*bands*(.69+.31*cos(phase*.6));
}

float cloud(vec2 uv) {
  vec2 p = floor(uv * vec2(.6,1.) * 2.)*.5;
  vec2 cell = floor(p/7.);
  vec2 f = smoothstep(vec2(0.),vec2(1.),fract(p/7.));
  return mix(mix(hash(cell),hash(cell+vec2(1.,0.)),f.x),
             mix(hash(cell+vec2(0.,1.)),hash(cell+1.),f.x),f.y)
    + hash(floor(p/2.))*.14 + hash(p)*.046;
}

void main() {
  vec3 ray = normalize(ahead + across*(ndc.x/lens.x) + above*(ndc.y/lens.y));
  if (reflected) ray.y *= -1.;
  vec3 rgb = horizon(ray);
  float align = max(0.,dot(ray,sun));
  float r = distance(ray,sun);
  float disc = (1.-smoothstep(.041,.045,r))*(1.-clouds);
  vec3 glow = mix(vec3(.4,.6,1.),vec3(1.,.67,.26),daylight)*(1.-clouds);
  rgb += glow * (.10*pow(align,16.) + .23*pow(align,200.) + .32*pow(align,760.));
  rgb = mix(rgb,mix(vec3(.85,.95,1.),vec3(1.,.997,.83),daylight),disc);
  if (ray.y > .01) {
    if (lit==7 && night>.01) rgb+=northernLights(ray)*night*(1.-clouds*.85);
    vec2 stars = ray.xz / (.35+ray.y) * 148.;
    float star = step(.994, hash(floor(stars))) * (1.-smoothstep(.025,.23,length(fract(stars)-.5)));
    rgb += star * night * (1.-clouds) * (.7+.28*sin(time*1.5+hash(floor(stars))*60.));
    vec2 p = ray.xz / (ray.y+.035)*18. + vec2(time*.32,0.);
    float cover = cloud(p)+clouds*.42;
    float edge = smoothstep(.684,.713,cover);
    float shade = smoothstep(.715,.91,cloud(p+vec2(0.,1.5)));
    vec3 vapor = mix(skyLow*.86,mix(vec3(.29,.38,.57),vec3(1.,.974,.886),daylight),shade);
    vapor += vec3(.22,.065,.02)*dusk + glow*pow(align,25.)*.13;
    vapor = mix(vapor,mix(skyHigh*.81,skyLow,.14+shade*.27),clouds);
    rgb = mix(rgb,vapor,edge*smoothstep(.018,.22,ray.y)*.82);
  }
  if (submerged) rgb = mix(waterFog(),rgb,.19);
  color=vec4(rgb,1.);
}
`;

export const landVertex = `#version 300 es
${shared}
layout(location=0) in vec4 cellSide;
layout(location=1) in vec4 data;
uniform vec4 lights[12];
out vec3 position;
out vec2 uv;
out vec3 lighting;
out vec3 normal;
flat out vec3 cell;
flat out int material;
flat out float variant, exposure;
const vec3 X=vec3(1,0,0),Y=vec3(0,1,0),Z=vec3(0,0,1);
const vec3 U[6]=vec3[](-Z,Z,X,X,X,-X);
const vec3 V[6]=vec3[](Y,Y,-Z,Z,Y,Y);
const vec3 N[6]=vec3[](X,-X,Y,-Y,Z,-Z);
void main() {
  cell = cellSide.xyz;
  material = int(data.x);
  variant = data.y/255.;
  int direction = int(cellSide.w);
  exposure = float(direction >> 3);
  int face = direction & 7;
  int corner = gl_VertexID & 3;
  uv = vec2(corner&1,corner>>1);
  if (face>=6) {
    vec2 tilt=normalize(vec2(1.,face==6?-1.:1.));
    float width=(uv.x-.5)*(.86+variant*.26);
    float wind=sin(time*1.7+cell.x*.37+cell.z*.47)*.058*uv.y;
    position=cell+vec3(.5+width*tilt.x+wind,uv.y*(.28+variant*.39),.5+width*tilt.y);
    normal=Y;
  } else {
    normal=N[face];
    position=cell+.5+normal*.5+U[face]*(uv.x-.5)+V[face]*(uv.y-.5);
    if (material==20) position.y=waterline;
  }
  lighting=vec3(0.);
  if (shadowPass) {
    gl_Position = face>=6 ? vec4(2.,2.,2.,1.) : vec4(lightPosition(position),1.);
    return;
  }
  float occlusion = data.w/255.;
  float ambient = mix(.37,1.,data.z/255.) * occlusion;
  if (normal.y>0.) ambient *= 1.035;
  else if(normal.y<0.) ambient *= .70;
  else ambient *= .88;
  vec3 artificial=vec3(0.);
  for(int i=0;i<12;i++){
    float energy=lights[i].w;
    if(energy==0.) break;
    vec3 toLight=lights[i].xyz-position;
    float r=dot(toLight,toLight);
    if(r<56.) artificial+=vec3(1.,.54,.15)*energy*(1.-smoothstep(4.,55.,r))
      * (1.45/(1.+.53*r)) * (dot(normal,toLight)>-.02?1.:.28);
  }
  lighting=shadowTone*ambient + artificial * (1.-.45*daylight);
  gl_Position=project(position);
}
`;

export const depthFragment = `#version 300 es
precision highp float;
void main() {}
`;

export const landFragment = `#version 300 es
${shared}
precision highp sampler2DShadow;
in vec3 position,lighting,normal;
in vec2 uv;
flat in vec3 cell;
flat in int material;
flat in float variant, exposure;
uniform sampler2DShadow depthMap;
uniform sampler2D mirror;
uniform vec2 viewport;
uniform vec3 focus;
uniform float progress;
uniform vec3 palette[22];
uniform bool shadows, reflections;
out vec4 color;

float sunVisibility(){
  if(!shadows) return .9;
  vec3 st=lightPosition(position+normal*.092)*.5+.5;
  st.z-=.00032;
  return texture(depthMap,st);
}

#ifndef SOLID
vec3 flower(){
  vec2 p=floor(uv*vec2(13.,12.));
  float stem=6.+floor(sin(p.y*.39+variant*5.)*1.2);
  if(material!=22 && length(vec2(p.x-stem,p.y-8.))<2.2) {
    if(p.x==stem&&p.y==8.) return vec3(1.,.63,.05);
    if(material==23) return vec3(1.,.91,.59);
    if(material==24) return vec3(.98,.32,.16);
    return vec3(.78,.64,.99);
  }
  float tuft=floor((p.x-6.)/(1.+p.y*.13));
  bool grass=mod(tuft,3.)==0. && p.y<3.+hash(vec2(tuft,variant))*7.;
  if(!grass && !(material!=22 && p.x==stem && p.y<=8.)) discard;
  return mix(vec3(.22,.48,.28),vec3(.84,.81,.31),uv.y*.74+variant*.15);
}

#endif
vec3 paint(int m){
#ifndef SOLID
  if(m>=22) return flower();
#endif
  vec3 rgb=palette[m];
  vec2 tex=floor(uv*12.)+floor(cell.xz*19.)+cell.y;
  float n=hash(tex);
  float shade=(variant-.5)*.11+(n-.5)*.075;
  if(m==1){
    if(normal.y==0. && uv.y<.84-.10*hash(vec2(tex.x,variant))) rgb=palette[2];
    else rgb=mix(vec3(.45,.65,.29),vec3(.79,.76,.30),variant*.70);
    if(normal.y<0.) rgb=palette[2];
  }
  if(m==4){
    float grain=hash(vec2(tex.x,floor(tex.y/6.)));
    shade+=grain*.16-.09;
    if(abs(normal.y)>.5){
      vec2 fromCenter=abs(floor(uv*12.)-5.5);
      float radius=max(fromCenter.x,fromCenter.y);
      if(radius<5.) rgb=palette[7]+.08*mod(radius,2.);
    }
  }
  if(m==5||m==13) {
    shade+=hash(floor(tex/2.))*.17-.08;
    if(m==5) rgb=mix(vec3(.095,.29,.23),vec3(.22,.57,.36),min(1.,cell.y*.02+variant*.43));
    else rgb=mix(vec3(.84,.27,.10),vec3(1.,.67,.10),variant);
  }
  if(m==7||m==11){
    vec2 scale=vec2(m==11?2.:1.,4.);
    vec2 tiles=uv*scale;
    if(m==11)tiles.x+=mod(floor(tiles.y),2.)*.5;
    float grain=hash(vec2(floor(tiles.y),variant));
    shade+=grain*.10-.045;
    // Estimate fractional coverage of joints narrower than one pixel.
    vec2 foot=clamp(fwidth(uv)*scale,.001,1.);
    vec2 width=vec2(.012,.065);
    vec2 dist=abs(fract(tiles+.5-width*.5)-.5);
    vec2 joint=clamp((width+foot)*.5-dist,vec2(0.),min(width,foot))/foot;
    rgb*=1.-.31*max(joint.x,joint.y);
    float edge=abs(fract(tiles.y-.455)-.5);
    rgb+=.065*clamp((.09+foot.y)*.5-edge,0.,min(.09,foot.y))/foot.y;
  }
  if(m==3||m==14||m==15||m==17||m==2){
    shade+=hash(floor(tex/vec2(4.,2.)))*.105-.055;
    if(m==17 && normal.y==0.){
      if(fract(uv.y*2.)<.047||fract(uv.x+floor(uv.y*2.)*.5)<.023)rgb*=.72;
    }
  }
  if(m==6) shade+=n>.92?.075:0.;
  if(m==16 && normal.y>.5 && cell.y>1.)rgb=palette[1];
  return rgb+shade;
}

void main(){
#ifndef SOLID
  if(reflected && position.y<waterline-.01) discard;
#endif
  vec3 delta = position-eye;
  float distanceToEye=length(delta);
  vec3 ray=delta/distanceToEye;
  vec3 N=normal;
  int m=material;
  vec3 base=paint(m);
  float alpha=1.;
  float ndotl=max(0.,dot(N,sun));
  float visible=ndotl>0.?sunVisibility():0.;
  vec3 rgb=base*(lighting+sunlight*ndotl*visible);
  vec2 c=abs(uv-.5);
  float edge=max(c.x,c.y);
  if(m==9){
    bool frame=edge>.42 || (normal.y==0. && (abs(c.y-.31)<.025 || abs(c.x-.27)<.022));
    if(frame) rgb=vec3(.37,.23,.17)*(.75+lighting);
    else rgb=mix(vec3(1.,.54,.11),vec3(1.,1.,.64),1.-smoothstep(.15,.46,edge));
  }
  if(m==10){
    vec2 q=floor(uv*16.);
    vec2 seam=q-vec2(5.,9.);
    if(q.x>8.+(q.y-8.)*.35)seam=q-vec2(11.,5.);
    float gem=abs(seam.x)*1.45+abs(seam.y);
    rgb=(palette[3]*.83+hash(floor(q/2.))*.1)*(lighting+sunlight*ndotl*visible);
    if(gem<6.)rgb*=.6;
    if(gem<4.9){
      rgb=seam.y>0.?vec3(1.,.80,.24):vec3(.91,.37,.04);
      if(seam.x<0.)rgb=mix(rgb,vec3(1.,.54,.10),.68);
      if(seam.x==1.&&seam.y>0.)rgb=vec3(1.,.97,.69);
    }
  }
  if(m==18||m==19) {
    float ring=length(uv-.5);
    if(ring<.32&&ring>.26 || ring<.14)rgb=m==19?vec3(1.,.96,.46):vec3(.75,.68,.55);
    else if(m==19) rgb=mix(rgb,vec3(1.,.52,.11),.72);
  }
#ifndef SOLID
  if(m==8){
    rgb=mix(rgb,vec3(.76,.94,1.),.56);
    alpha=edge>.46?.76:.25;
  }
  if(m==20) {
    vec2 p=position.xz;
    vec2 waves=vec2(sin(p.x*2.4+p.y+time*.9)+sin(p.y*3.2-time*1.3),
                    cos(p.y*3.4+p.x*.4+time)+sin(p.x*4.1-time))*.004;
    vec2 st=gl_FragCoord.xy/viewport;
    vec3 reflection=reflections?texture(mirror,clamp(st+waves,.001,.999)).rgb:horizon(reflect(ray,N));
    float grazing=pow(1.-abs(ray.y),3.);
    vec3 water=mix(vec3(.075,.48,.54),vec3(.21,.70,.66),visible*.76);
    rgb=mix(water*(.32+.68*daylight),reflection,.28+grazing*.60);
    float shine=max(0.,dot(normalize(reflect(ray,normalize(N+vec3(waves.x,0.,waves.y)*13.))),sun));
    rgb+=vec3(1.,.89,.59)*pow(shine,750.)*.9*(1.-clouds);
    float glint=hash(floor(p*vec2(2.,9.)));
    if(glint>.974)rgb+=abs(sin(time*.66+glint*300.))*.19;
    alpha=.74+grazing*.23;
  }else
#endif
  if(exposure>.5&&exposure<1.5){
    // Only flooded faces filter sunlight. A lamp viewed from a step away
    // still glows, even if the surface is several blocks overhead.
    float depth=max(0.,waterline-position.y);
    float path=submerged?min(distanceToEye,depth):depth;
    float warm=clamp(lighting.r-lighting.b,0.,1.);
    float tint=smoothstep(.35,5.5,path)*(m==9||m==19 ? .09 : .67-warm*.21);
    rgb=mix(rgb,waterFog(),tint);
    if(daylight>.05&&visible>0.&&depth>.05){
      vec2 q=position.xz+position.y*vec2(.31,.44)+vec2(time*.25,-time*.2);
      float bands=sin(q.x*2.4+cos(q.y*3.+time*.4))+sin(q.y*3.2+sin(q.x*1.9-time*.7));
      float caustic=1.-smoothstep(.01,.23,abs(bands));
      rgb+=vec3(.13,.23,.16)*caustic*daylight*visible*ndotl*(1.-tint);
    }
  }
  if(rain>0. && exposure>1.5 && m!=8 && m!=9 && m!=10 && m<18){
    float grain=hash(floor(position.xz*8.));
    float cold=smoothstep(snowline-1.,snowline+1.,position.y);
    float dust=smoothstep(.05,.82,rain*cold+.26*(grain-.5));
    vec3 powder=vec3(.87,.93,1.)*(lighting+sunlight*visible)*(.93+.13*grain);
    rgb=mix(rgb*(1.-.13*rain),powder,dust*(.82+.14*variant));
  }
  if(!reflected && m<20 && all(equal(cell,focus))){
    float stroke=max(.009,fwidth(edge)*1.4);
    rgb=mix(rgb,vec3(1.,.94,.62),smoothstep(.5-stroke,.5,edge)*.90);
    if(progress>0. && hash(floor(uv*15.))<progress*.8) rgb*=.62;
  }
  float haze=1.-exp(-pow(distanceToEye*(.0093+rain*(.013+snow*.006)),2.));
  rgb=mix(rgb,horizon(ray),haze*.91);
  if (submerged) {
    float falloff=smoothstep(.25,6.,distanceToEye);
    if(m==9||m==19) falloff*=.19;
    vec3 filterColor=mix(vec3(1.),vec3(.47,.92,1.),falloff);
    rgb=mix(rgb*filterColor,waterFog(),smoothstep(.4,17.,distanceToEye));
  }
  color=vec4(rgb,alpha);
}
`;
