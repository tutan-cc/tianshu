shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
uniform float light_level=1.;
uniform float serving=0.;
uniform vec3 feet=vec3(0.0);
uniform float activity=0.;
varying vec3 w;
void vertex(){w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
 if(w.y<.224){discard;}
 vec2 p=w.xz-feet.xz;
 float dist=length(vec2(abs(p.x)-.094,p.y+.083));
 float t=TIME;
 float wave=sin(w.z*127.+w.x*37.+t*1.73)*.39+sin(w.x*95.+w.z*14.+t)*.36;
 float inside=1.-smoothstep(.13,.26,dist);
 float rings=sin(247.*dist-4.31*t+.57*wave);
 wave+=.21*rings*inside;
 vec3 n=normalize(vec3(.095*wave,1.,.094*cos(w.x*97.+t)+.037*rings*inside));
 vec3 v=normalize(CAMERA_POSITION_WORLD-w);
 vec3 r=reflect(-v,n);
 vec3 c=mix(vec3(.42,.263,.119),vec3(.231,.335,.188),serving);
 float gleam=pow(abs(dot(r,normalize(vec3(.23,.713,-.568)))),59.);
 float ed=1.-max(.0,dot(n,v));
 float bright=.44*gleam+.113*pow(max(0.,sin(28.*r.x+5.*r.y)),6.)+.041*wave+.31*ed;
 bright+=.095*inside*pow(max(0.,rings),8.)*(.68+.32*sin(t*2.1+p.x*76.));
 float rip=sin(158.*dist-2.6*t+wave);
 float contact=1.-smoothstep(.034,.081,dist+.0017*wave);
 float highlight=exp(-390.*abs(dist-.050-.0023*wave))+.4*exp(-480.*abs(dist-.062-.002*sin(1.2*t)-.002*wave));
 bright+=highlight*.47+.067*rip*inside*exp(-13.*dist);
 c*=1.-.56*contact;
 c+=vec3(.80,.89,.87)*(.035+.055*wave)*inside;
 c+=vec3(1.,.885,.66)*bright*(.78+.22*activity);
 ALBEDO=c*light_level;
 ALPHA=clamp(.68+.094*serving-.39*inside+.18*ed+.45*bright,.27,.96);
}
