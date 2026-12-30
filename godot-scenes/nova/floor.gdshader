shader_type spatial;
uniform sampler2D refl : filter_linear;
render_mode unshaded,cull_disabled;
uniform sampler2D menu : filter_linear_mipmap;
uniform sampler2D desk : filter_linear_mipmap;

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
 float late=1.-bright;
vec3 warm=vec3(1.0,.90,.73);
 float border=min(abs(w.y-12.53),min(abs(w.x-.07),abs(w.x-18.53)));
 vec2 uv=vec2(SCREEN_UV.x,1.0-SCREEN_UV.y);
 vec3 grit=texture(grainmap,w.xy*.51).rgb-.5;
 uv+=grit.gb*.005;
 vec3 ref=texture(refl,uv).rgb*.4;
 for(int u=0;u<6;u++){float ang=float(u)*2.4;ref+=texture(refl,uv+.004*vec2(cos(ang),sin(ang)*1.6)).rgb*.1;}
 ref=ref*ref;
float ao=1.0;
  for(int j=0;j<2;j++){
   float y=6.38+4.09*float(j);
   vec2 d=vec2(max(abs(w.x-4.42)-2.27,0.0),w.y-y);
   ao-=.46*exp(-1.04*dot(d,d));
   vec2 a=vec2(max(abs(w.x-4.42)-2.27,abs(mod(w.x-.19,.94)-.47)),abs(w.y-y)-1.1);
   ao-=.48*exp(-8.0*dot(a,a));
  }
  ao*=.72+.28*smoothstep(.0,.8,min(abs(w.x-15.6),abs(w.x-13.8)));
 float fres=pow(1.-abs(V.z),3.);
 vec3 base=vec3(.335,.301,.278)*(1.+grit.x*1.31+grit.y*.20)+.052*k;
 float contact=mix(.15,1.,vis)*ao;
 float foot=length((w.xy-eye.xy)-vec2(.025,-.042));
 contact*=.54+.46*smoothstep(.02,.43,foot);
 cl=base*contact*(vec3(bright)+late*vec3(.042,.064,.114));
 cl+=ref*(.32+.35*fres)*ao*(.91+.14*grit.z);
 cl+=vec3(1.,.76,.49)*(.058*exp(-min(border,min(abs(w.x-13.8),abs(w.x-15.6)))*5.)+.068*irradiance.b);
 cl+=vec3(.035,.082,.15)*irradiance.g;
 vec2 seam=abs(fract(w.xy+.5)-.5);
 cl*=.84+.16*smoothstep(.0,.004,min(seam.x,seam.y));
 ALBEDO=finish_color(cl);
}
