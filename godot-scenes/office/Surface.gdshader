shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D grain:repeat_enable,filter_linear_mipmap;
uniform sampler2D marble:repeat_enable,filter_linear_mipmap;
uniform sampler2D sky1:repeat_enable,filter_linear_mipmap;
uniform sampler2D sky2:repeat_enable,filter_linear_mipmap;
uniform sampler2DArray radiance:filter_linear_mipmap,repeat_enable;
uniform sampler2D contact:filter_linear_mipmap,repeat_disable;
uniform vec3 pigment;
uniform float night=0.;
uniform float lamp=1.;
uniform float display_on=0.;
uniform vec4 desk=vec4(0.);
uniform float desk_y=0.;
uniform float desk_axis=0.;
uniform int mode=0;
uniform int finish=0;
varying vec3 W;
varying vec3 N;
void vertex(){
 W=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
 N=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
float sq(float f){return f*f;}
float beam(vec2 d){return exp(-dot(d,d));}
float energy(vec3 c){return dot(c,vec3(.224,.693,.083));}
vec3 encode_light(vec3 c){
 // Compress over-range light before it reaches the 8-bit Compatibility buffer.
 c=max(vec3(.0),c);
 return sqrt(c/(.701+c)) * 1.046;
}
vec3 outside(vec3 d,vec3 viewer){
 float phi=atan(-d.z,-d.x);
 // Choose the panorama offset at the actual return window, not from camera rotation alone.
 float at_north=viewer.x-d.x*viewer.z/min(-.001,d.z);
 float u=fract(phi*.856+.704+.314*smoothstep(7.19,7.33,at_north)*smoothstep(.0,.04,-d.z));
 float v=.55-1.654*d.y;
 // Keep the far skyline anchored. Nearby water shows a small parallax offset.
 float q=smoothstep(.55,.86,v);
 u=fract(u+.00117*q*(viewer.z*d.x-viewer.x*d.z));
 float w=u*.826+.090;
 vec2 t=vec2(w,clamp(v-.046*(w-.5),.007,.99));
 vec2 t2=vec2(.879+(fract(u+.5)-.5)*.72,clamp(v-.018,.009,.985));
 float k=smoothstep(.022,.129,u)*(1.-smoothstep(.888,.983,u));
 vec3 day=vec3(0.);
 if(night<1.)day=mix(textureLod(sky1,t2,.45).rgb,textureLod(sky1,t,.45).rgb,k);
 vec3 dusk=vec3(0.);
 if(night>0.)dusk=mix(textureLod(sky2,t2,.55).rgb,textureLod(sky2,t,.55).rgb,k);
 vec3 color=mix(day*day*1.97+vec3(.046,.058,.079),dusk*dusk*1.11+.002,night);
 color=mix(color,mix(vec3(1.63,2.,2.45),vec3(.008,.02,.063),night),smoothstep(.94,1.15,v));
 color=mix(color,mix(vec3(1.52,1.91,2.6),vec3(.008,.018,.05),night),1.-smoothstep(-.12,.036,v));
 return color;
}
vec3 room_ray(vec3 p,vec3 dir,vec3 low,vec3 high,vec3 center){
 vec3 d=mix(low,high,step(vec3(0.),dir))-p;
 vec3 dt=d/(dir+vec3(.000013));
 float len=clamp(min(dt.x,min(dt.y,dt.z)),.0,13.);
 return normalize(p+dir*len-center);
}
vec3 environment(vec3 p,vec3 r,float level){
 vec3 center=vec3(12.585,1.52,10.532);
 vec3 bounds=vec3(8.5,0.,7.33);
 vec3 farend=vec3(16.76,2.98,14.9);
 float idx=6.;
 if(p.x<7.30&&p.z>7.03){
  bool near_couch=p.z<10.656;
  center=near_couch?vec3(1.973,1.04,9.189):vec3(3.31,1.35,11.918);
  idx=near_couch?2.:0.;
  bounds=vec3(0.,0.,7.09);
  farend=vec3(7.15,2.98,14.97);
 }else if(p.z<7.03&&p.x<7.31){
  center=vec3(3.693,1.386,3.611);idx=4.;
  bounds=vec3(0.,0.,0.);farend=vec3(7.,2.98,6.886);
 }else if(p.x>7.31&&p.z<8.49){
  center=vec3(14.217,1.42,4.318);idx=8.;
  bounds=vec3(7.31,0.,0.);farend=vec3(19.43,2.98,8.49);
 }
 vec3 d=room_ray(clamp(p,bounds+.03,farend-.03),r,bounds,farend,center);
 vec2 uv=vec2(.5+atan(d.z,d.x)*.15915494,clamp(.5-asin(clamp(d.y,-.999,.999))*.31830989,.024,.976));
 vec4 v=textureLod(radiance,vec3(uv,idx+step(1.,night)),level);
 if(night>0. && night<1.)v=mix(v,textureLod(radiance,vec3(uv,idx+1.),level),night);
 vec3 sky=mix(vec3(2.19,2.68,3.23),vec3(.112,.153,.273),night);
 return 4.*v.rgb*v.rgb + v.a*v.a*sky;
}

uniform sampler2D timber_orm : repeat_enable,filter_linear_mipmap;
uniform sampler2D tile_orm : repeat_enable,filter_linear_mipmap;
uniform sampler2D stone_orm : repeat_enable,filter_linear_mipmap;
uniform sampler2D brushed : repeat_enable,filter_linear_mipmap;
float oak_detail(vec2 st){
 vec3 t=texture(timber_orm,st*vec2(.78,.42)).rgb;
 return clamp((t.g-.57)*3.+(t.b-.24)*.26,-.085,.085);
}
float stone_detail(vec2 st){
 vec3 t=texture(stone_orm,st*.42).rgb;
 return clamp((t.g-.143)*1.29+t.b*.044,-.05,.085);
}
float tile_detail(vec2 st){return texture(tile_orm,st).g-.537;}
float machine(vec2 st){return length(texture(brushed,st*2.6).rg-.5);}

void fragment(){
 vec3 view=normalize(CAMERA_POSITION_WORLD-W);
 vec3 n=normalize(N);
 if(dot(n,view)<-.012)n=-n;
 vec3 light_data=COLOR.rgb*COLOR.rgb*vec3(1.12,1.21,2.15);
 float ao=clamp(UV2.x,0.,1.);
 float sun=clamp(UV2.y,0.,1.);
 vec3 sky=vec3(.806,.933,1.146);
 vec3 amber=vec3(1.26,.965,.698);
 vec3 bounce=vec3(1.052,1.,.934);
 vec3 tint=pigment;
 vec3 ray=reflect(-view,n);
 float grazing=pow(1.-clamp(dot(view,n),0.,1.),4.);
 float up=max(0.,n.y);
 vec2 uv=UV;
 bool office=W.x<7.31&&W.z>7.03;
 bool staff=W.x>7.25&&W.z<8.48;
 float height=max(0.,2.98-W.y);
 float detail_occ=0.;
 vec2 texel=vec2(-1.);
 if(up>.97 && W.y<.031 && (mode==4||mode==5)){
   texel=W.xz*80.;
 }else if(up>.961 && mode==8 && office && abs(W.y-.788)<.004){
   texel=vec2(0.,1280.)+(W.xz-vec2(1.20,12.197))*248.;
 }else if(up>.94 && mode==5 && abs(W.y-.375)<.004 && office){
   texel=vec2(1600.,0.)+(W.xz-vec2(1.176,9.))*280.;
 }else if(up>.94 && mode==5 && abs(W.y-.811)<.004 && W.z<4.2 && W.x<6.){
   texel=vec2(1080.,1280.)+(W.xz-vec2(1.111,2.69))*210.;
 }else if(n.z>.96 && office && (abs(W.z-7.17)<.004||mode==9)){
   texel=vec2(mode==9?864.:0.,1600.)+W.xy*120.;
 }else if(desk_axis!=0.&&up>.94&&abs(W.y-desk_y)<.004){
   vec2 delta=W.xz-desk.xy;
   texel=desk.zw+100.*(desk_axis<0.?delta.yx:delta);
 }
 if(texel.x>=0.&&texel.y>=0.){
   vec2 hi=texture(contact,texel/2048.).rg;
   detail_occ=hi.g;
   float incidence=dot(normalize(staff?vec3(-.37,.63,-1.):vec3(-1.,.61,-.51)),n);
   sun=max(incidence,0.)*hi.r;
 }
 vec2 step_world=fwidth(W.xz);
 float fluteWidth=fwidth(uv.x);
 if(finish==9)uv.x*=.04;
 vec3 b=texture(grain,uv*vec2(1.035,.72),-.42).rgb-vec3(.504,.496,.489);
 vec3 f=texture(grain,uv*vec2(2.12,2.45),-.36).rgb-vec3(.504,.496,.489);
 float rough=.0;
 float reflection=.0;
 float fresnel=.0;
 vec3 coat=vec3(1.);
 float jitter=.0;
 if(mode==1||mode==10){
  float grainR=b.r*1.23+f.r*.397;
  if(finish==9){
   // Blend the machined groove profile towards its mean when undersampled.
   float footprint=max(fluteWidth, length(fwidth(W)) * 12.5);
   float relief=1.-smoothstep(.045,.285,footprint);
   float phase=abs(fract(UV.x+.5)-.5);
   // Conserve the average darkness at oblique angles. Only the fundamental
   // remains visible for a period covering two to four pixels.
   float radius=.155+min(.24,footprint*.67);
   float groove=(1.-smoothstep(.014,radius,phase))*.17/(.014+radius);
   float harmonic=.17+.16*cos(6.2831853*phase)*(1.-smoothstep(.135,.38,footprint));
   float cover=mix(harmonic,groove,relief);
   tint*=1.-.66*cover;
   vec3 flatN=abs(n.x)>abs(n.z)?vec3(sign(n.x),0.,0.):vec3(0.,0.,sign(n.z));
   vec3 filteredN=normalize(mix(flatN,n,relief));
   grazing=pow(1.-clamp(dot(view,filteredN),0.,1.),4.);
   ray=reflect(-view,filteredN);
   grainR*=mix(.46,.78,relief);
  }
  if(finish==7)grainR*=.91;
  tint*=1.+grainR;
  rough=3.27+f.g*.62;
  reflection=.021;fresnel=.148;
  jitter=.039;
 }else if(mode==2){
  tint*=1.+b.g*.446+f.g*.329;
 }else if(mode==3){
  tint*=1.+b.g*.806+f.g*.759;
  reflection=.025;fresnel=.226;rough=3.39+f.b*.82;
  jitter=.034;
 }else if(mode==4){
  tint*=1.+b.g*1.39+f.g*1.256;
  tint*=1.-.088*abs(n.z)+.053*abs(n.x);
  if(up>.75&&W.y<.05){
   vec2 fine=1.-smoothstep(vec2(.002),vec2(.009),step_world);
   float yarn=sin(W.x*420.)*fine.x*.048+sin(W.z*428.)*fine.y*.046;
   tint*=.982+yarn+f.g*.114;
  }
  tint=mix(tint,vec3(.93,.903,.843),grazing*.138);
 }else if(mode==5){
  tint*=1.+b.b*1.13+f.b*.636;
  rough=2.99+b.g*.44; reflection=.027;fresnel=.187;
  jitter=.007;
  if(W.y<.007&&up>.94){
   vec2 d=abs(fract(W.xz/1.42)-.5);
   vec2 grad=max(step_world*.5,vec2(.001));
   vec2 seams=smoothstep(vec2(.498)-grad,vec2(.4998)+grad,d)*min(vec2(1.),.003/grad);
   tint*=1.-.205*max(seams.x,seams.y)+.024*sin(dot(floor(W.xz/1.42),vec2(8.264,2.83)));
   reflection=.055;fresnel=.373;rough=2.417+b.g*.58;
  }
 }else if(mode==6){
  tint*=.63+.061*b.g;
  reflection=.42;fresnel=.34;rough=2.09+f.b*.406;
  if(finish==11){tint*=.735;rough=1.84+b.g*.58;}
  coat=mix(pigment,vec3(1.),.21);
  jitter=.009;
 }else if(mode==7||mode==13){
  reflection=mode==13?.066:.051;fresnel=.32;
  rough=mode==13?1.8:2.44;
  if(mode==13)tint*=.55;
 }else if(mode==8){
  vec3 mineral=texture(marble,uv).rgb;
  tint=pow(max(mineral,vec3(.02)),vec3(2.02));
  float vein=clamp(mineral.r*.89+.31*mineral.g,0.,1.);
  tint*=.862+.24*vein;
  reflection=.109;fresnel=.36;rough=1.956-.725*vein+.344*b.b;jitter=.006;
 }else if(mode==9){
  if(abs(W.x-9.597)<.001){
   // Mineral and charcoal pigment on unprimed linen.
   vec2 u=vec2((13.376-W.z)/1.281,(W.y-1.746)/1.168)+.5;
   vec3 paper=vec3(.86,.785,.663)*(.99+.39*b.g+.36*f.g);
   vec3 ink=texture(grain,vec2(u.x*.81,u.y*.575)).rgb-.5;
   float terrain=u.y+.247*u.x-.136*sin(5.6*u.x+1.55)+.106*ink.b+.057*f.g;
   vec3 sienna=mix(vec3(.393,.25,.117),vec3(.616,.455,.28),smoothstep(.16,.75,u.x)+.084*ink.g);
   tint=mix(paper,sienna,1.-smoothstep(.564,.578,terrain));
   float c0=u.y+u.x*.09+.069*sin(6.25*u.x+3.)-.05*cos(3.34*u.x)+.04*ink.b+.015*f.g;
   tint=mix(tint,vec3(.068,.063,.052)*(.88+1.42*b.g+1.26*f.g),1.-smoothstep(.347,.352,c0));
   tint=mix(tint,paper,1.-smoothstep(.126,.135,terrain));
   tint=mix(tint,vec3(.648,.453,.199),.8*(1.-smoothstep(.0015,.0045,abs(terrain-.62))));
  }else if(abs(W.z-11.765)<.001){
   vec2 u=vec2((8.337-W.x)/.916,(W.y-1.811)/1.261)+.5;
   float v=u.y+.038*b.b+.028*f.g+.025*sin(u.x*4.6);
   tint=mix(vec3(.034,.08,.081),vec3(.242,.359,.337),smoothstep(.13,.537,v));
   tint=mix(tint,vec3(.846,.753,.59),smoothstep(.38,.724,v))*(1.+f.g*.62+b.b*.38);
   float crest=u.y+.009*sin(u.x*9.6)+.015*f.g;
   tint=mix(tint,vec3(.811,.542,.241),(.44+.29*f.b)*(1.-smoothstep(.0007,.009,abs(crest-.381))));
  }else if(abs(W.x-9.796)<.001){
   vec2 u=vec2((7.37-W.z)/.897,(W.y-1.657)/1.267)+.5;


   tint=vec3(.84,.77,.65)*(.98+f.g*.43+b.g*.29);
   tint=mix(tint,vec3(.45,.177,.081),.89*(1.-smoothstep(.037,.039,length((u-vec2(.667,.72))*vec2(1.,1.413)))));
   for(int i=0;i<5;i++){
    float k=float(i);
    float p=.48-.093*k+.104*sin(u.x*4.+2.17*k)+.042*sin(u.x*10.-k*.64)+.017*sin(u.x*27.+k*.51)+.049*b.b+.019*f.g;
    float w=(1.-smoothstep(p-.013,p+.006,u.y))*smoothstep(p-.318,p+.062,u.y);
    tint=mix(tint,mix(vec3(.373,.462,.424),vec3(.019,.063,.055),k*.24)*(.97+.72*f.g),w*(.72+.061*k));
   }
  }else{
  float t=uv.y+.050*sin(5.5*uv.x+1.)+.032*sin(10.*uv.x);
  float z=t+b.g*.094+f.b*.086;
  tint*=.974+f.g*.301+b.g*.19;
  tint=mix(tint,tint*vec3(.237,.358,.271),exp(-sq((z-.431)*7.3))*(.716+.19*sin(uv.x*10.)));
  tint=mix(tint,vec3(.406,.48,.42),exp(-sq((z+.068*sin(uv.x*18.)-.574)*18.))*.41);
  }
 }
 float sk=light_data.r;
 float wall=0.;
 float local=0.;
 if(office){
  wall=1.054*exp(-max(0.,14.97-W.z)*3.14)*exp(-height*1.48);
  wall+=1.074*exp(-abs(14.97-W.z)*5.8)*exp(-height*6.4)*smoothstep(.0,.32,W.x)*smoothstep(.0,.5,7.1-W.x);
  local+=beam((W.xz-vec2(7.,12.953))*vec2(5.,2.45))*.364;
  local+=beam((W.xz-vec2(2.586,12.634))*vec2(4.16,4.14))*exp(-abs(W.y-.80)*4.)*lamp*1.43;
 }else{
  if(W.x>9.4&&W.x<10.02&&W.z>8.51&&W.z<12.337)wall=1.065*exp(-height*1.974)*exp(-pow(abs(W.z-10.42)*.492,6.));
  wall+=.324*exp(-abs(14.717-W.z)*4.)*exp(-height*1.56);
  if(W.x>7.34&&W.x<7.91&&W.z<6.45){
   local+=.67*exp(-abs(W.x-7.36)*3.5)*exp(-height*1.71)*exp(-sq((W.z-3.6)*1.51));
  }
  local+=.496*beam((W.xz-vec2(13.312,14.417))*vec2(.706,2.36))*exp(-abs(W.y-1.44)*2.24);
  local+=.418*beam((W.xz-vec2(10.66,6.187))*vec2(1.309,3.55))*exp(-abs(W.y-2.08));
 }
 vec3 light_day=sky*(.101*ao+sk*2.44)+bounce*(.023*ao+light_data.g*.899);
 light_day+=vec3(1.052,.973,.846)*sun*2.034;
 vec3 light_night=vec3(.035,.054,.108)*(.495*ao+1.52*sk);
 float electric=light_data.b;
 vec3 source=mix(light_day,light_night,night);
 source+=amber*(mix(.374,.846,night)*electric+mix(.983,1.52,night)*(wall+local)*(.308+.692*ao));
 // Directional spill, contact at joinery and a cooler falloff near exterior glazing.
 source*=mix(.586,1.015,smoothstep(.025,.92,ao));
 if(night>0.){
  float windowWeight=max(exp(-max(0.,W.x)*.695),staff?exp(-max(0.,W.z)*.845):0.);
  source+=night*windowWeight*vec3(.024,.051,.113)*ao;
 }
 if(up<.95 && W.y<.33)source*=.636+.364*smoothstep(.0,.33,W.y);
 if(W.x>9.49&&W.x<11.586&&W.z>8.431&&W.z<12.624){
  float wallEdge=(1.-smoothstep(.0,.32,abs(W.x-9.53)));
  float graze=exp(-sq((W.y-2.52)*1.36));
  source+=wallEdge*graze*vec3(.207,.166,.108);
  float under=smoothstep(10.64,10.84,W.x)*(1.-smoothstep(11.23,11.586,W.x));
  under*=smoothstep(8.431,8.78,W.z)*(1.-smoothstep(11.764,12.624,W.z));
  source*=1.-under*(1.-smoothstep(.055,.89,W.y))*.324;
 }
 if(finish==1){
  source=mix(source,vec3(.604,.555,.493)*mix(1.,.62,night),.172);
  source+=vec3(1.16,.99,.77)*max(0.,n.y)*mix(.302,.51,night);
 }
 if(finish==2)source+=sky*sk*.81*(1.-night);
 if(mode==5&&up>.8&&W.y<.01){
  source+=vec3(.044,.038,.034)*smoothstep(7.6,11.5,W.x)*(1.-night);
 }
 // Soft pools from the integrated oak shelves, reveals and ceiling slots.
 if(W.y>2.51&&W.x>7.36){
  float lintel=exp(-abs(W.z-7.77)*7.)*smoothstep(12.1,12.6,W.x)*(1.-smoothstep(14.57,15.13,W.x));
  float endwall=exp(-abs(W.z-6.304)*5.11)*exp(-sq((W.x-10.58)*.868));
  float cove=exp(-abs(W.x-9.823)*4.2)*exp(-pow(abs(W.z-10.404)*.49,6.));
  source+=vec3(1.32,1.08,.796)*(lintel*.673+endwall*.42+cove*.47)*exp(-height*7.);
 }
 if(W.y>.63 && ((W.z>7.165 && W.z<7.76 && W.x>3.92 && W.x<6.4)||(W.z>14.018 && W.z<14.685 && W.x>14.937 && W.x<16.67))){
  float ytop=mod(2.937-W.y,.57);
  float shelf=exp(-5.82*ytop)*exp(-4.4*abs(W.z-(W.x<7.?7.502:14.34)));
  source+=vec3(1.,.69,.384)*shelf*(.29+.71*ao)*mix(1.06,1.62,night);
 }
 if(finish==8){
  vec2 t=vec2(abs(n.z)>.7?W.x:W.z,W.y);
  vec3 lime=texture(grain,t*vec2(.38,2.71)).rgb-.5;
  float cloud=texture(grain,t*vec2(.197,.481)).b-.5;
  float ripple=texture(grain,t*vec2(.193,4.37)+lime.rr*.003).r-.5;
  tint*=1.+cloud*.38+lime.b*.244+ripple*.206;
  if(W.y>.775&&W.y<2.93&&abs(W.z-14.97)<.0006&&W.x>.072&&W.x<6.69){
   vec2 relief=texture(contact,(vec2(1648.,1612.)+vec2(W.x-.069,W.y-.747)*60.)/2048.).rg;
   source*=1.-(.36*relief.r+.534*relief.g)*smoothstep(.78,1.03,W.y)*(1.-smoothstep(2.356,2.708,W.y))*smoothstep(.10,.40,W.x)*(1.-smoothstep(6.14,6.639,W.x));
  }else if(abs(W.x-9.53)<.00051&&W.y>1.065&&W.y<2.115&&W.z>8.63&&W.z<12.216){
   vec2 relief=texture(contact,(vec2(1600.,973.)+vec2(12.228-W.z,W.y-1.057)*123.)/2048.).rg;
   source*=1.-(.36*relief.r+.57*relief.g)*smoothstep(1.065,1.294,W.y)*(1.-smoothstep(1.93,2.095,W.y))*smoothstep(8.648,8.882,W.z)*(1.-smoothstep(11.93,12.183,W.z));
  }
  rough=3.7;reflection=.013;fresnel=.068;
 }
 source*=max(.136,1.-.875*detail_occ);
 if(abs(W.x-9.530)<.00045 && W.y>1.985 && W.y<2.775 && W.z>9.329 && W.z<11.51){
  vec2 markUV=(vec2(1600.,800.)+vec2(11.534-W.z,W.y-1.96)*200.)/2048.;
  source*=1.-.85*texture(contact,markUV).r;
 }
 if(finish==3){
  reflection=.025;fresnel=.14;rough=2.5;coat=vec3(1.,.79,.48);
 }
 vec3 c=tint*source;
 if(reflection>0.){
  vec3 h=normalize(ray+jitter*vec3(b.b,f.g,b.g));
  vec3 spec=environment(W,h,rough);
  if(mode==5&&up>.95&&W.y<.038&&W.x>7.31){
   vec2 place=W.xz+ray.xz*2.93/max(.031,ray.y);
   float slot=exp(-sq((place.y-7.77)*4.41))*exp(-sq((place.x-13.58)*.814));
   float alcove=exp(-sq((place.x-9.81)*4.5))*exp(-sq((place.y-10.42)*.56));
   spec+=vec3(.846,.68,.494)*(slot+alcove);
   if(ray.x<-.1 && W.x>11.501){
    vec3 hit=W+ray*((11.503-W.x)/ray.x);
    float plinth=smoothstep(8.38,8.739,hit.z)*(1.-smoothstep(12.09,12.48,hit.z))*(1.-smoothstep(.78,1.167,hit.y));
    vec3 reflected=mix(vec3(.085,.087,.064),vec3(.589,.409,.242),smoothstep(9.38,9.88,hit.z));
    spec=mix(spec,reflected*mix(.83,.48,night),.86*plinth);
   }
  }
  c+=spec*coat*(1.-.91*detail_occ)*(reflection+fresnel*grazing)*(.12+.88*ao);
  vec3 d=normalize(staff?vec3(-.37,.63,-1.):vec3(-1.,.61,-.51));
  float sparkle=pow(max(0.,dot(d,h)),128./max(1.,rough));
  c+=sun*vec3(1.,.946,.875)*sparkle*reflection*4.*(1.-night);
  if(mode==3)c+=vec3(.057,.061,.067)*grazing*ao*(1.-night*.7);
 }
 if(finish>=4 && finish<=6 && abs(n.x)>.86){
  // Native screen content. The panels are still reflective from the aisle.
  float xpos=W.x<8.6?7.425:(W.x<12.6?10.927:(W.x<15.6?14.087:17.249));
  float mid=W.x<8.6?(W.z>2.04?2.84:1.294):(W.z>2.33?3.065:1.659);
  float w=W.x<8.6?.53:.508;
  vec2 t=vec2(.5-(W.z-mid)*sign(W.x-xpos)/(w-.014),.5+(W.y-.808-w*.548)/(.555*w));
  vec3 base=vec3(.022,.039,.057);
  vec3 accent=finish==5?vec3(.137,.489,.447):vec3(.122,.317,.534);
  if(finish==6){
   float wave=sin(t.x*4.+.9)*.189 + t.x*.384;
   base+=accent*(.296+smoothstep(wave-.2,wave+.16,t.y));
   base+=vec3(.61,.733,.867)*exp(-sq((t.y-wave-.158)*3.6));
  }else{
   base+=accent*.146;
   if(t.x<.177)base*=.46;
   if(t.y>.867)base+=vec3(.066,.076,.082);
   if(t.x>.212 && t.x<.954 && t.y>.174 && t.y<.754){
    vec2 q=(t-vec2(.212,.174))/vec2(.742,.58);
    float curve=.263+.265*q.x+.126*sin(7.*q.x)+.092*sin(17.*q.x)+.056*sin(34.*q.x);
    base+=accent*.108+accent*step(q.y,curve)*.291;
    base+=vec3(.26,.71,.60)*exp(-sq((q.y-curve)*45.));
    base+=vec3(.26,.13,.038)*exp(-sq((q.y-.28-.191*sin(8.*q.x))*49.));
   }
   if(t.x>.04&&t.x<.144&&t.y>.24&&t.y<.82)base+=vec3(.13,.16,.17)*step(.783,fract(t.y*11.));
  }
  c+=base*mix(1.13,.724,night);
 }
 if(mode==13&&display_on>.5){
  c+=mix(vec3(.019,.061,.073),vec3(.541,.719,.718),smoothstep(-.5,.923,sin((W.y+W.x*.4+W.z*.4)*5.)));
 }
 if(mode==11){
  c=tint*mix(4.995,6.31,night);
  if(lamp<.5&&length(W-vec3(2.605,1.065,12.60))<.1)c=vec3(.028,.026,.018);
 }
 if(mode==12)c=outside(-view,CAMERA_POSITION_WORLD);

 vec2 suv=abs(n.y)>.65?W.xz:(abs(n.x)>.6?W.zy:W.xy);
 if(mode==1 || mode==10)c*=1.+oak_detail(suv)*.89;
 if(mode==5 || mode==8)c*=1.+stone_detail(suv)*1.12;
 if(mode==6)c+=vec3(.042,.037,.023)*machine(suv)*(.36+grazing)*ao;
 if(mode==3||mode==4)c*=1.+tile_detail(suv*2.9)*.119;
 if(mode==5 && W.y<.035)c*=.79+.21*smoothstep(.0,.55,length(W.xz-CAMERA_POSITION_WORLD.xz));
 if(staff && W.y>.65 && W.y<1.28 && mode!=11 && mode!=12)c+=vec3(.007,.016,.033)*night*ao;
 ALBEDO=encode_light(c);
}
