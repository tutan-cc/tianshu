shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D baked:filter_linear,repeat_disable;
uniform sampler2D grain:filter_linear_mipmap,repeat_enable;
uniform sampler2D entry:filter_linear_mipmap,repeat_enable;
uniform sampler2D bath:filter_linear_mipmap,repeat_enable;
uniform sampler2D bed:filter_linear_mipmap,repeat_enable;
uniform int kind=0;
uniform vec3 paint;
uniform bool dynamic_part=false;
uniform float dim=0.;
varying vec3 world;
varying vec3 norm;
varying vec3 local;
void vertex(){
 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 norm=MODEL_NORMAL_MATRIX*NORMAL;
 local=VERTEX;
}
vec3 probe(vec3 pos,vec3 dir,float level){
 bool inroom=pos.z< -2.265;
 bool inbath=pos.x>1.776&&!inroom;
 vec3 low=inroom?vec3(.02,.01,-6.53):(inbath?vec3(1.81,.01,-2.2):vec3(.05,.01,-2.29));
 vec3 high=inroom?vec3(3.62,2.73,-2.24):(inbath?vec3(3.64,2.73,-.01):vec3(1.76,2.73,-.01));
 vec3 center=inroom?vec3(2.047,1.22,-3.57):(inbath?vec3(2.52,1.55,-.268):vec3(1.15,1.29,-1.32));
 vec3 hit=max((high-pos)/(dir+vec3(.00001)),(low-pos)/(dir+vec3(.00001)));
 vec3 q=normalize(pos+dir*max(.08,min(hit.x,min(hit.y,hit.z)))-center);
 vec2 coord=vec2(.5+atan(q.x,-q.z)/6.2831853,.5-asin(clamp(q.y,-1.,1.))/3.141593);
 if(inroom)return textureLod(bed,coord,level).rgb;
 if(inbath)return textureLod(bath,coord,level).rgb;
 return textureLod(entry,coord,level).rgb;
}
void fragment(){
 vec3 n=normalize(norm);
 vec3 v=normalize(CAMERA_POSITION_WORLD-world);
 vec3 p=world;
 float facing=abs(dot(n,v));
 vec3 w=pow(abs(n),vec3(6.));w/=max(.001,w.x+w.y+w.z);
 vec3 coord=dynamic_part?local:p;
 vec2 uv=coord.zy*w.x+coord.xz*w.y+coord.xy*w.z;
 vec3 base=paint;
 float gloss=.025;
 float blur=5.;
 if(kind==1||kind==5){
  float oak=texture(grain,uv*vec2(1.39,.51)).r;
  base*=1.+(oak-.5)*.116;
  gloss=.041;
 }else if(kind==12||kind==15||kind==17){
  float stone=texture(grain,uv*.56).g;
  base*=1.+(stone-.5)*(kind==15?.31:.175);
  gloss=kind==15?.087:.047;
  blur=kind==15?2.6:3.8;
 }else if(kind==10||kind==8||kind==20||kind==14||kind==19||kind==4){
  base*=1.+(texture(grain,uv*2.7).b-.5)*.22;
  gloss=kind==10?.07:.01;
 }else if(kind==23||kind==2||kind==22||kind==25||kind==18){
  gloss=kind==22?.96:(kind==23?.84:(kind==2?.64:.39));
  blur=kind==22?.28:(kind==2?2.35:1.4);
 }else if(kind==24||kind==7){gloss=.065;blur=1.8;}
 vec3 l=texture(baked,UV).rgb;
 l=2.6*l*l;
 if(dynamic_part){
  l=vec3(.54,.525,.49)*(.81+.21*max(0.,n.y)+.14*p.y);
 }
 if(kind==8&&p.z< -4.15){
  vec3 nn=faceforward(n,-v,n);
  float ndl=max(0.,dot(nn,normalize(vec3(1.805,2.59,-4.137)-p)));
  vec3 key=vec3(.22,.215,.205)+vec3(.73,.72,.697)*ndl;
  key+=vec3(.36,.155,.038)*exp(-3.9*distance(p,vec3(2.69,.74,-3.99)));
  l=mix(key,clamp(l,vec3(.32),vec3(1.12)),.29);
  if(p.x>2.89)l=mix(l,key*.86,.68);
  base*=.971;
 }
 if(kind==10){l=clamp(l,vec3(.19),vec3(.86));}
 if(kind==2||kind==23||kind==24)l=max(l,vec3(.18));
 if(kind==0&&p.z< -.52&&p.z> -1.13&&p.x<.53&&p.y>.83&&p.y<.888){
  if(p.x>.135&&p.x<.511&&p.z< -.531&&p.z> -1.12)discard;
  base=vec3(.48,.474,.46);l=vec3(.54);gloss=.56;blur=2.8;
 }
 if(kind==2&&p.z< -.5&&p.z> -1.14&&p.x<.55&&p.y<.90&&p.y>.735){
  l=vec3(.345);gloss=.39;blur=4.;
 }
 if(kind==25&&dynamic_part){gloss=.14;blur=2.;base=vec3(.079,.109,.125);}
 vec3 lin=pow(base,vec3(2.2))*l;
 vec3 lamp=p.z< -2.26?vec3(1.8,2.63,-4.137):(p.x>1.78?vec3(2.6,2.6,-1.18):vec3(1.13,2.58,-1.2));
 vec3 d=lamp-p;
 float spec=max(0.,dot(n,normalize(normalize(d)+v)));
 float f=pow(1.-min(facing,1.),4.);
 vec3 ref=probe(p,reflect(-v,n),blur);
 lin=mix(lin,pow(ref,vec3(2.2)),min(.99,gloss*(1.+2.25*f)));
 lin+=vec3(1.,.99,.964)*pow(spec,kind==15?180.:90.)*gloss*4./(1.+.38*dot(d,d));
 if(kind==3&&p.y>2.73){
  vec2 a=p.xz-vec2(1.805,-4.137);
  float halo=exp(-5.7*max(length(a)-.21,0.));
  lin=lin*.85+vec3(.029)+vec3(.24,.31,.45)*halo;
 }
 if(kind==11)lin=vec3(2.);
 if(kind==1&&p.y>1.6&&p.z> -2.22)lin*=.76;
 if(kind==12||kind==15){
  if(p.y<.02){
   vec2 nearest=max(abs(p.xz-vec2(2.34,-5.076))-vec2(1.04,.79),vec2(0.));
   lin*=1.-.43*exp(-length(nearest)*11.);
   lin*=1.-.42*exp(-abs(p.x-.63)*12.)*smoothstep(4.27,4.44,-p.z);
  }
 }
 if(kind==10&&p.z< -4.18){
  lin=mix(lin,vec3(.036,.032,.039)*(.86+.36*abs(n.y)),.43);
 }
 if(kind==8&&p.z< -4.15){
  float crease=sin(71.*p.x+14.*sin(9.*p.z)+6.*sin(p.x*12.+p.z*6.))*.35+sin(152.*p.z+11.*sin(p.x*13.+p.z*9.))*.2;
  lin*=1.+.072*crease;
 }

 if(kind==6)lin=vec3(2.,1.06,.32);
 if(p.x>1.791&&p.z> -2.25)lin*=1.-dim*.84;
 if(p.y>2.735)lin=mix(lin,base*.34,.36);
 if(kind==1)lin*=vec3(.973,.985,1.036);
 vec3 result=pow(max(lin,vec3(.0)),vec3(.45455));
 ALBEDO=min(result,vec3(.81))+vec3(.19)*(1.-exp(-max(result-vec3(.81),vec3(0.))*5.26));
}
