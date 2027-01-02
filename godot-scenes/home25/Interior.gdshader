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

float ink_line(vec2 q,vec2 a,vec2 b){
 vec2 axis=b-a;
 return length(q-a-axis*clamp(dot(q-a,axis)/dot(axis,axis),0.,1.));
}
float jersey_print(vec2 q) {
 float d=ink_line(q,vec2(.6,0.),vec2(0.,0.));
 d=min(d,ink_line(q,vec2(0.),vec2(0.,.5)));
 d=min(d,ink_line(q,vec2(0.,.5),vec2(.6,.5)));
 d=min(d,ink_line(q,vec2(.6,.5),vec2(.6,1.)));
 d=min(d,ink_line(q,vec2(.6,1.),vec2(0.,1.)));
 d=min(d,ink_line(q,vec2(.99,0.),vec2(.99,1.)));
 d=min(d,ink_line(q,vec2(1.58,0.),vec2(1.58,1.)));
 d=min(d,ink_line(q,vec2(.99,.5),vec2(1.58,.5)));
 d=min(d,ink_line(q,vec2(1.954,0.),vec2(1.954,1.)));
 d=min(d,ink_line(q,vec2(2.34,0.),vec2(2.34,1.)));
 d=min(d,ink_line(q,vec2(2.34,.02),vec2(2.98,.98)));
 d=min(d,ink_line(q,vec2(2.98,0.),vec2(2.98,1.)));
 float aa=clamp(length(fwidth(q))*.36,.008,.17);
 return 1.-smoothstep(.089-aa,.089+aa,d);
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
  l*=1.-.15*exp(-abs(p.y-.536)*23.)*(1.-smoothstep(2.76,3.11,p.x));
 }
 if(dynamic_part && p.z< -5.55 && p.y>1.48 && (kind==14 || kind==20 || kind==7)){
  vec3 sn=faceforward(n,-v,n);
  vec3 ld=normalize(vec3(1.8,2.62,-4.14)-p);
  l=vec3(.24,.24,.25)+vec3(.62,.616,.59)*max(0.,dot(sn,ld));
  if(kind==20)base=vec3(.47,.46,.49);
  if(kind==14){
   base=vec3(.545,.538,.561);
   base*=1.-.83*jersey_print(vec2((UV.x-.5)*3.08+1.49,(1.-UV.y-.385)*9.6));
   l*=1.-.12*smoothstep(1.94,2.47,p.y);
  }
  if(kind==7)base=vec3(.96,.946,.92);
  base*=1.+.24*(texture(grain,uv*vec2(3.,2.)).b-.5);
  if(kind==14)l*=1.-.36*exp(-pow(length((p.xy-vec2(1.74,2.31))*vec2(7.,6.)),2.))*(1.-smoothstep(-5.88,-5.81,p.z));
 }
 if(kind==10 && p.z< -4.2 && p.y>.38)l*=.76;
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
 if(kind==8||kind==20||kind==14||kind==4||kind==19){
  lin=mix(lin,vec3(.205,.193,.17),gloss*(1.+2.25*f));
 }else{
  vec3 ref=probe(p,reflect(-v,n),blur);
  lin=mix(lin,pow(ref,vec3(2.2)),min(.99,gloss*(1.+2.25*f)));
 }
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
  float lower=smoothstep(.275,.405,p.y);
  float cast=1.-.29*smoothstep(.436,.523,p.y);
  float cloth=texture(grain,p.xy*vec2(2.5,4.)).b-.5;
  float press=p.x+1.17*(p.y-.39);
  float crease=.12*exp(-pow(abs(press-1.731)*31.,2.))-.09*exp(-pow(abs(press-1.706)*36.,2.));
  crease+=.13*exp(-pow(abs(p.x-.43*p.y-2.644)*24.,2.))-.08*exp(-pow(abs(p.x-.43*p.y-2.612)*28.,2.));
  vec3 sheet=vec3(.037,.034,.042)*(.83+.13*lower+.17*abs(n.y)+cloth*.18+crease)*cast;
  lin=mix(lin,sheet,.89);
 }
 if(kind==8&&p.z< -4.15){
  float crease=sin(71.*p.x+14.*sin(9.*p.z)+6.*sin(p.x*12.+p.z*6.))*.35+sin(152.*p.z+11.*sin(p.x*13.+p.z*9.))*.2;
  float fade=1.-smoothstep(.003,.014,length(fwidth(p)));
  lin*=1.+.058*crease*fade;
  lin+=vec3(.025,.021,.015)*f*fade;
 }

 if(kind==6)lin=vec3(2.,1.06,.32);
 if(p.x>1.791&&p.z> -2.25)lin*=1.-dim*.84;
 if(p.y>2.735)lin=mix(lin,base*.34,.36);
 if(kind==1)lin*=vec3(.973,.985,1.036);

 if(kind==1||kind==5)lin*=1.+oak_detail(uv);
 if(kind==12||kind==15){
  float surf=stone_detail(uv)+.106*tile_detail(uv*.69);
  lin*=1.+surf;
  if(p.y<.03){
   float d=length(p.xz-CAMERA_POSITION_WORLD.xz);
   lin*=.75+.25*smoothstep(0.,.48,d);
   vec3 bounce=vec3(.95,.84,.66)*.064*exp(-length(p.xz-vec2(.61,-.88))*1.93);
   lin+=bounce;
  }
 }
 if(kind==2)lin+=vec3(.041,.046,.052)*machine(uv)*(.28+f);
 if(kind==8 || kind==10){
  float fiber=sin(740.*uv.x)*sin(906.*uv.y);
  lin*=1.+fiber*.041*(1.-smoothstep(.0008,.004,length(fwidth(uv))));
  lin+=vec3(.022,.013,.004)*exp(-length(p.xz-vec2(3.12,-4.1))*2.55);
 }
 if(kind!=6 && kind!=11 && p.z< -2.32)lin+=vec3(.174,.082,.027)*exp(-length(p-vec3(3.27,.75,-4.01))*2.91);
 vec3 result=pow(max(lin,vec3(.0)),vec3(.45455));
 ALBEDO=min(result,vec3(.81))+vec3(.19)*(1.-exp(-max(result-vec3(.81),vec3(0.))*5.26));
}
