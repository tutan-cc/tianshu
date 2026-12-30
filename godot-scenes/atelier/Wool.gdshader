shader_type spatial;
render_mode unshaded,cull_disabled;
uniform vec3 dye;
uniform float shine;
uniform float exponent;
uniform float lift;
uniform float textile;
uniform float collar;
varying vec3 point;
varying vec3 cloth_normal;
varying vec3 to_eye;
void vertex(){
 point=VERTEX;
 cloth_normal=NORMAL;
 to_eye= (vec4(-(MODELVIEW_MATRIX * vec4(VERTEX,1.)).xyz,0.) * MODELVIEW_MATRIX).xyz;
 VERTEX.y+=lift*smoothstep(.96,1.483,VERTEX.y);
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
 vec3 n=normalize(cloth_normal);
 vec3 v=normalize(to_eye);
 if (dot(n,v)<0.) n=-n;
 vec3 k=normalize(vec3(-.56,.74,.70));
 vec3 f=normalize(vec3(.68,.2,.58));
 vec3 b=normalize(vec3(.73,.57,-.82));
 float NdotV=clamp(dot(n,v),0.,1.);
 float key=max(0.,dot(n,k));
 float fill=max(0.,dot(n,f));
 float bounce=max(0.,dot(n,b));
 vec3 light=vec3(.30,.293,.295)+(.13*n.y)+vec3(1.03,1.,.948)*key+vec3(.52,.565,.65)*fill+vec3(.87,.85,.81)*bounce;
 float rim=pow(1.-NdotV,3.)*(.17+.83*max(0.,n.y))*.006;
 float spec=(pow(max(0.,dot(n,normalize(k+v))),exponent)*.96+pow(max(0.,dot(n,normalize(f+v))),exponent)*.48+pow(max(0.,dot(n,normalize(b+v))),exponent)*.65);
 float a=abs(point.x);
 float ao=1.;
 // Armholes, trouser break, inside leg and shadow of the jaw.
 ao-=.27*exp(-pow(abs(a-.161)/.027,2.))*smoothstep(1.0,1.28,point.y)*(1.-smoothstep(1.33,1.48,point.y));
 ao-=.24*(1.-smoothstep(.0,.088,a))*smoothstep(.60,.86,point.y)*(1.-smoothstep(1.0,1.18,point.y));
 ao-=.21*(1.-smoothstep(.01,.125,a))*smoothstep(1.39,1.53,point.y);
 ao-=.26*(1.-smoothstep(.015,.14,point.y));
 float line=abs(a-(1.559-point.y)*.85);
 ao-=collar*(.12*exp(-line*64.)+.18*smoothstep(1.46,1.55,point.y))*(1.-smoothstep(.055,.091,a))*smoothstep(1.37,1.45,point.y);
 float fill_ao=clamp(UV.x,0.,1.);
 float upper=clamp(UV.y,.0,1.);
 float contact=.18+.82*pow(mix(fill_ao,upper,.36),1.32);
 vec3 c=(dye*light+vec3(spec*shine+rim))*ao*contact;
 c+=.0029*vec3(.91,.95,1.)*textile*smoothstep(.3,.92,fill_ao);
 float grain=fract(52.982*fract(dot(point.xy+point.zy*.52,vec2(1237.,7569.))));
 float closeup=1.-smoothstep(.0009,.0032,length(fwidth(point)));
 c*=1.+textile*closeup*(.049*(grain-.5)+.011*sin(2150.*(point.x+.59*point.y)));

 float nap=pow(1.-clamp(abs(dot(n,v)),0.,1.),2.4);
 vec2 twill=vec2(point.x+point.z*.38,point.y);
 float diag=sin((twill.x+twill.y*.61)*1210.);
 c*=1.+textile*closeup*diag*.066;
 c+=textile*nap*vec3(.006,.008,.013)*contact;
 if(shine>.1)c+=vec3(.0035,.003,.002)*machine(twill);
 ALBEDO=OUTPUT_IS_SRGB?max(1.055*pow(max(c,vec3(.0001)),vec3(.416667))-.055,vec3(.0)):c;
}
