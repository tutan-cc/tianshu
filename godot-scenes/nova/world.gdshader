shader_type spatial;
render_mode unshaded,cull_disabled;
uniform sampler2D menu : filter_linear_mipmap;
uniform sampler2D desk : filter_linear_mipmap;

uniform sampler2D metal_map : filter_linear_mipmap_anisotropic,repeat_enable;
uniform float bright=1.0;
varying vec3 w;
varying vec3 n;
void vertex(){
 w=vec3(VERTEX.x,-VERTEX.z,VERTEX.y);
 n=vec3(NORMAL.x,-NORMAL.z,NORMAL.y);
}
vec3 picture(sampler2D src,vec2 p){return pow(texture(src,p/vec2(1536,1024)).rgb,vec3(2.18));}
uniform sampler2D probes : filter_linear, repeat_disable;
uniform sampler2D grainmap : filter_linear_mipmap_anisotropic, repeat_enable;
vec3 cell(vec2 p,float z){
 vec2 tile=vec2(mod(z,8.),floor(z/8.));
 return texture(probes,(tile+clamp(p/vec2(19.2,13.2),vec2(.002),vec2(.998)))/vec2(8.,9.)).rgb;
}
vec3 sample_light(vec3 p){
 float z=clamp(p.z*20.-.5,0.,70.99);
 return mix(cell(p.xy,floor(z)),cell(p.xy,floor(z)+1.),fract(z));
}
vec3 finish_color(vec3 x){
 x=max(x,vec3(.0));
 x=mix(vec3(dot(x,vec3(.213,.715,.072))),x,.954);
 return pow(x/(.937+.231*x),vec3(.455));
}
float hash(vec2 st){return fract(52.982*fract(dot(st,vec2(.06711,.005837))));}
void fragment(){
 vec3 eye=vec3(CAMERA_POSITION_WORLD.x,-CAMERA_POSITION_WORLD.z,CAMERA_POSITION_WORLD.y);
 vec4 c=vec4(UV,UV2);
 vec3 N=normalize(n);vec3 V=normalize(eye-w);
 if(dot(V,N)<0.0)N=-N;
 vec3 r=reflect(-V,N);
 float speck=hash(floor(w.xy*301.0));
 float shade=.62+.10*N.z+.092*N.x-.075*N.y;
 vec2 light=mod(w.xy-vec2(1.8,1.65)+1.68,3.36)-1.68;
 float k=exp(-.65*dot(light,light));
 shade+=.19*k+.10*smoothstep(2.45,3.39,w.z);
 shade*=.75+.25*smoothstep(.0,.65,w.z);
 float spec=pow(max(dot(r,normalize(vec3(.3,-.5,1.0))),0.0),22.0)*.087+.035*pow(1.0-max(0.0,dot(V,N)),3.0);
 vec3 cl=c.rgb*(shade+min(1.8,c.w))*vec3(1.07,1.01,.94)+spec;
 if(c.w>.8)cl=c.rgb*(1.32+c.w*.25);
 vec3 irradiance=sample_light(w+N*.086);
 float vis=clamp(1.08-irradiance.r*.97,.17,1.);
 if(length(c.rgb)>.42)vis=mix(vis,1.,.38*smoothstep(.44,2.18,w.z));
 float late=1.-bright;
 vec3 q=vec3(mod(w.x-1.8+1.55,3.1)-1.55,mod(w.y-1.7+1.515,3.03)-1.515,3.29-w.z);
 float shade2=clamp(dot(normalize(vec3(-q.xy,q.z)),N),0.0,1.0);
 float gl=exp(-dot(q.xy,q.xy)*1.35);
 float vlight=pow(max(0.0,dot(normalize(vec3(-q.xy,q.z)),r)),26.0);
 float border=min(abs(w.y-12.53),min(abs(w.x-.07),abs(w.x-18.53)));
 float wall=abs(N.z)<.08?1.0:0.0;
 vec2 surf=vec2(N.x*w.y-N.y*w.x,w.z);
 vec2 panel=abs(fract(surf/vec2(.933,3.4))-.5);
 vec2 uvw=abs(N.z)>.65?w.xy:surf;
 vec3 noise_rgb=texture(grainmap,uvw*.61).rgb-.5;
 float grain=noise_rgb.g*3.;
 vec3 warm=vec3(1.0,.90,.73);
 float crown=exp(-abs(w.z-3.37)*3.4);
 vec3 env=(.47+.35*shade2+.33*gl+.21*N.z)*vec3(1.0,.962,.918);
 env+=warm*(.5*crown+.28*exp(-border*2.8)+.34*exp(-abs(w.z-.16)*9.0));
 env*=1.0-.29*exp(-border*4.0)*(1.0-abs(N.y)*float(border==abs(w.y-12.53))-abs(N.x)*float(border!=abs(w.y-12.53)));
 cl=c.rgb*env*(.16+.84*vis)*(1.0+.065*grain)+spec*.46+vlight*.052*vis;
 if(w.x>2.82&&w.x<2.9&&w.y<2.78&&w.z<1.062)cl*=.63+.37*smoothstep(.1,.33,fract(w.y*53.0));
 if(w.z>1.41&&w.y>12.4){
 float r2=min(abs(w.x-4.42),min(abs(w.x-7.36),abs(w.x-9.6)));
 cl+=warm*.186*exp(-r2*r2*1.8-abs(2.57-w.z)*2.0)*c.rgb;
 }
 if(wall>.5 && c.w<.01){

  float ceiling=exp(-abs(w.z-3.37)*4.);
  float pool=exp(-1.35*pow(abs(mod(surf.x+1.5,2.75)-1.375),2.)-1.22*pow(abs(w.z-2.64),2.));
  cl*=.87+.55*ceiling+.34*pool+.21*smoothstep(.0,2.1,w.z);
  cl+=warm*(.075*ceiling+.023*pool+.09*exp(-abs(w.z-.156)*12.));
  if(w.x>10.6)cl*=.81+.19*smoothstep(.0,1.58,w.z);
 }
 if(c.w>.3)cl=c.rgb*(1.5+c.w*.77);
 if(c.w<.1 && length(c.rgb)>.47 && wall>.5){
 cl*=1.0-.42*smoothstep(.496,.50,panel.x);
 cl+=.17*warm*exp(-.91*pow(abs(w.z-2.8),2.0))*gl;
 }
 if(c.w>1.24 && c.w<1.26){
  vec2 st;
  if(w.z<1.38&&w.y<12.0){
   if(w.x>10.8)st=vec2(.5-sign(w.x-14.7)*(mod(w.y,4.2)-(mod(w.y,4.2)>1.67?2.20:1.14))/.598,.5-(w.z-1.04)/.332);
   else st=vec2(.5-sign(-N.y)*(.5-fract((w.x-2.07)/.94))*.94/.598,.5-(w.z-1.04)/.332);
  }else if(w.x<10.0)st=vec2(.5+(w.x-(w.x<5.0?2.2:8.67))/1.8,.5-(w.z-1.67)/1.09);
  else st=vec2(.5+(w.x-12.28)/1.75,.5-(w.z-2.11));
  st=clamp(st,0.0,1.0);
  cl=picture(desk,mix(mix(vec2(1008,446),vec2(1194,463),st.x),mix(vec2(1008,537),vec2(1194,565),st.x),st.y))*1.12;
  float slit=smoothstep(.8,1.,abs(st.y*2.-1.));
  cl*=1.-.29*slit;
  if(w.z<1.38 && w.y<12.){
    float id=w.x>10.8 ? floor(w.y/4.2)+step(1.67,mod(w.y,4.2))+2.*step(14.7,w.x):floor((w.x-2.07)/.94)+step(.0,N.y)+2.*step(8.3,w.y);
    float variant=mod(id,4.);
    if(variant<.5)cl*=vec3(.90,.96,1.07);
    else if(variant<1.5)cl=mix(cl,cl.bgr,.37)*vec3(.89,.8,1.09);
    else if(variant<2.5)cl*=vec3(.66,.73,.76);
    else cl=cl.gbr*vec3(.79,.93,.98);
    if((variant==1. || variant==2.) && st.x>.18 && st.x<.86 && st.y>.123 && st.y<.819){
     vec2 panel=(st-vec2(.18,.123))/vec2(.68,.696);
     cl=mix(cl,vec3(.012,.023,.046),.92);
     if(panel.y<.074)cl=vec3(.116,.15,.222);
     else if(panel.x<.21)cl=vec3(.043,.064,.097);
     else if(panel.x>.252 && panel.x<.943 && panel.y<.58)cl=mix(cl,vec3(.06,.237,.45),.67*panel.x+.23);
     else if(panel.y>.647 && panel.y<.92 && fract(panel.y*15.)<.21 && panel.x>.255 && panel.x<.82)cl=vec3(.212,.306,.347);
    }
    if(st.y>.936)cl=vec3(.009,.016,.037);
    if(st.y>.952 && st.y<.98 && st.x>.33 && st.x<.67 && fract(st.x*31.)<.57)cl=vec3(.3,.67,.95);
    if(st.x>.026 && st.x<.061 && st.y<.49 && fract(st.y*9.)>.46)cl=mix(cl,vec3(.81,.94,1.),.68);
  }
 }
 if(c.w==12.0){
 vec2 st=clamp(vec2(.5+(w.y-3.12)/.59,.5-(w.z-1.013)/1.726),0.0,1.0);
 cl=picture(menu,vec2(963,438)+st*vec2(54,166))*.84;
 }
 if(c.w==13.0){
 vec2 st=clamp(vec2(.5+(w.y-(w.y<1.85?1.21:2.48))/1.18,.5-(w.z-2.055)/.61),0.0,1.0);
 cl=picture(menu,vec2(493,254)+st*vec2(171,92))+vec3(.11);
 }
 if(c.w==14.0){
 vec2 st=vec2(fract((w.y-.155)/.17),fract((1.255-w.z)/.27));
 cl=picture(menu,vec2(794.0,414.0)+vec2(31.0,43.0)*st+vec2(32.0*mod(floor((w.y-.155)/.17),3.0),66.0*mod(floor((w.z-1.0)/.27),2.0)));
 }
 if(c.w==16.0||c.w==17.0){ vec2 a=vec2(.5-(w.y-(c.w==16.0?6.73:7.758))/.811,.5-(w.z-1.65)/1.17);cl=picture(menu,vec2(399.0,221.0)+vec2(a.x*139.0,a.y*86.0+13.0*a.x))*.69;if(c.w==17.0)cl=picture(desk,vec2(1021.0,447.0)+a*vec2(153.0,114.0))*.78; }
if(c.w<.2){
  if(abs(c.w-.0625)<.001){
    vec2 tile=uvw*2.24;
    vec2 etched=texture(metal_map,tile).rg*2.-1.;
    vec3 axis=abs(N.z)>.65?vec3(1.,0.,0.):normalize(vec3(N.y,-N.x,0.));
    vec3 brushed=normalize(N+.43*(axis*etched.x+cross(axis,N)*etched.y));
    float glint=pow(max(dot(reflect(-V,brushed),normalize(vec3(-q.xy,q.z))),0.),18.);
    float ridges=abs(etched.x)+abs(etched.y);
    cl+=vec3(.86,.93,1.)*(.012+.095*glint+.029*ridges)*vis;
  }
  if(abs(c.w-.125)<.001){
    float seam=abs(abs(mod(w.x-2.54+.47,.94)-.47)-.129);
    float cord=(1.-smoothstep(.0004,.002,seam))*step(.32,fract(w.z*107.));
    if(w.x<7.0 && abs(N.y)>.72 && w.z>.53)cl+=vec3(.058)*cord;
    cl*=1.+noise_rgb.g*.25;
  }
  float leather=1.-smoothstep(.028,.115,length(c.rgb));
  float grazing=pow(1.-abs(dot(V,N)),3.);
  float hot=pow(max(0.,dot(normalize(vec3(-q.xy,q.z)),r)),65.);
  vec3 finish=(.011+.012*noise_rgb.g+.026*grazing+.041*hot)*vec3(.78,.85,1.)*leather;
  cl=(cl*(1.+noise_rgb.b*.083)+finish)*(.64+.36*vis);
  float strip=smoothstep(2.82,3.39,w.z);
  float warmth=irradiance.b*(.42+.58*bright);
  vec3 ambient=vec3(.97,.963,.96)*bright+late*vec3(.063,.078,.127);
  cl*=ambient;
  if(w.z>3.28 && N.z<-.91)cl+=vec3(.32,.31,.30)*bright*c.rgb;
  if(wall>.5)cl+=c.rgb*bright*(.11+.25*gl)*vis*smoothstep(.22,2.13,w.z);
  if(w.z>.77 && w.z<.83 && N.z>.8)cl+=vec3(.008,.012,.02)*(.4+irradiance.g);
  cl*=mix(1.,.74,leather);
  if(w.z>.758 && w.z<.769 && N.z>.85 && w.x<7.0){
   float local=mod(w.x-2.54+.47,.94)-.47;
   float yy=abs(w.y-(w.y<8.4?6.38:10.47));
   float wear=exp(-pow(abs(yy-.61)*16.,2.)-pow(abs(local)*4.,2.));
   cl+=wear*(.012+.035*noise_rgb.b)*vec3(.99,.89,.77);
  }
  cl+=vis*(.021+c.rgb*.64)*vec3(1.,.65,.31)*warmth*(.87+strip*.66);
  cl+=vis*vec3(.20,.53,1.)*(.10+c.rgb*.76)*irradiance.g*(1.55+late*2.6);
  cl+=.047*vec3(.75,.85,1.)*irradiance.g*leather;
 }else if(c.w>4. && c.w<10. && w.z>3.0){cl*=pow(bright,3.);}
 ALBEDO=finish_color(cl);
}
