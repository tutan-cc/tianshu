shader_type spatial;
render_mode unshaded,cull_disabled;
uniform sampler2D portrait : source_color,filter_linear_mipmap_anisotropic;
uniform sampler2D fibers : repeat_enable,filter_linear_mipmap_anisotropic;
uniform int mode;
uniform float light_level=1.0;
uniform float blink=0.;
varying vec3 w;
varying vec3 nrm;
varying vec3 local_n;
uniform bool moving_legs=false;
uniform vec2 dip;
mat2 turn(float a){
 return mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
}
void vertex(){
 if(moving_legs){
  float side=sign(VERTEX.x);
  float phase=side<0.?dip.x:dip.y;
  float lift=smoothstep(0.,.36,phase)*(1.-smoothstep(.62,1.,phase));
  float swing=1.-smoothstep(.29,.68,phase);
  float hip=.61*lift-.063*swing*(1.-lift);
  float shin=.21*lift-.063*swing*(1.-lift);
  float knee=smoothstep(.47,.59,VERTEX.z+.38*(.59-VERTEX.y));
  float ankle=1.-smoothstep(.126,.205,VERTEX.y);
  vec2 root=vec2(.06,.62), joint=vec2(.52,.595), heel=vec2(.771,.137);
  vec2 tip=root+turn(hip)*(joint-root);
  vec2 thigh=root+turn(hip)*(VERTEX.zy-root);
  vec2 calf=tip+turn(shin)*(VERTEX.zy-joint);
  vec2 foot=tip+turn(shin)*(heel-joint)+VERTEX.zy-heel;
  float weight=smoothstep(.04,.32,VERTEX.z);
  VERTEX.zy=mix(VERTEX.zy,mix(thigh,mix(calf,foot,ankle),knee),weight);
  NORMAL.zy=turn(weight*mix(hip,shin*(1.-ankle),knee))*NORMAL.zy;
  vec2 pivot=vec2(side*.111,.06);
  mat2 yaw=turn(-side*.377*swing*weight);
  VERTEX.xz=pivot+yaw*(VERTEX.xz-pivot);
  NORMAL.xz=yaw*NORMAL.xz;
 }

 w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 nrm=normalize(MODEL_NORMAL_MATRIX*NORMAL);
 local_n=NORMAL;
}
void fragment(){
 vec3 n=normalize(nrm),v=normalize(CAMERA_POSITION_WORLD-w);
 vec3 key=normalize(vec3(-.45,1.,.34));
 float up=dot(n,key);
 float rim=pow(1.-abs(clamp(dot(v,n),-1.,1.)),4.);
 float highlight=pow(max(0.,dot(normalize(key+v),n)),15.);
 vec3 c=COLOR.rgb;
 float fleck=texture(fibers,UV*3.9).g-.5;
 float noise=texture(fibers,UV*.89).g-.5;
 float tint=.705+.246*up+.066*n.y;
 vec3 warm=vec3(1.,.928,.833);
 if(mode==5||mode==6||mode==7){
  vec2 st=UV;
  vec2 pix=st*vec2(1024.,1536.);
  if(mode==5){
   float dx=min(abs(pix.x-455.),abs(pix.x-578.));
   float e=(1.-smoothstep(18.,35.,dx))*(1.-smoothstep(11.,25.,abs(pix.y-326.)));
   st.y-=blink*e*19./1536.;
  }
  c*=texture(portrait,st).rgb;
  if(mode==5){
   vec3 cover=mix(vec3(.12,.094,.08),vec3(.789,.601,.504),smoothstep(312.,370.,pix.y));
   c=mix(cover,c,smoothstep(-.04,.39,local_n.z));
  }else if(mode==7){
   vec3 side=mix(vec3(.85,.665,.56),vec3(.62,.671,.58),smoothstep(558.,632.,pix.y));
   side=mix(side,vec3(.12,.21,.168),smoothstep(1296.,1319.,pix.y)*(1.-smoothstep(1340.,1356.,pix.y)));
   c=mix(side,c,smoothstep(-.05,.33,local_n.z));
   c*=.85+.155*up+.052*local_n.z;
  }
  c*=vec3(1.,.943,.868)*(.935+.07*up+.035*local_n.z);
  c+=vec3(.032,.02,.011)*rim;
 }else if(mode==8){
  c*=.79+.156*sin(185.*UV.x+13.*UV.y)+.13*noise;
  c+=vec3(1.,.84,.72)*(.082*highlight+.045*rim);
 }else{
  c*=warm*tint;
  if(mode==1){
   c*=1.+.69*noise+fleck*.86;
   c+=vec3(.072,.068,.062)*rim+.016*highlight;
  }
  if(mode==2){
   c*=1.+.39*fleck+.24*noise;
   c+=vec3(.054,.034,.026)*(highlight+rim);
   if(w.z< -5.8 && w.y<.47){c*=mix(vec3(.82,.75,.71),vec3(1.),smoothstep(.218,.458,w.y));}
   if(w.z< -5.8 && w.y<.236){
    c=mix(c,c*vec3(.84,.83,.76),1.-smoothstep(.1,.231,w.y));
   }
  }
  if(mode==3||mode==4){
   c+=vec3(1.,.89,.72)*((mode==4?.39:.128)*highlight+.081*rim);
  }
 }
 ALBEDO=clamp(c*light_level,vec3(.001),vec3(1.));
}
