shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
uniform float light_level=1.;
uniform float serving=0.;
uniform vec2 immersion;
uniform vec3 left_ankle;
uniform vec3 right_ankle;
uniform float activity=0.;
varying vec3 w;
void vertex(){w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
 if(w.y<.224){discard;}
 vec2 a=w.xz-left_ankle.xz;
 vec2 b=w.xz-right_ankle.xz;
 a+=vec2(3.*(1.-step(.001,immersion.x)),0.);
 b+=vec2(3.*(1.-step(.001,immersion.y)),0.);
 float wet=dot(a,a)<dot(b,b)?immersion.x:immersion.y;
 vec2 ankle=dot(a,a)<dot(b,b)?a:b;
 vec2 p=ankle;
 float dist=length(ankle*vec2(1.07,.94));
 float t=TIME;
 float wave=sin(w.z*127.+w.x*37.+t*1.73)*.39+sin(w.x*95.+w.z*14.+t)*.36;
 float inside=wet*(1.-smoothstep(.13,.26,dist));
 float rings=sin(221.*dist-3.82*t+.48*wave)*(1.-smoothstep(.004,.016,fwidth(dist)));
 wave+=(.13+.10*activity+1.8*wet*(1.-wet))*rings*inside;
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
 bright+=highlight*(.19+.097*max(0.,dot(n,v)))+.052*rip*inside*exp(-13.*dist);
 highlight*=wet;
 contact*=wet;
 c*=1.-.41*contact-.08*inside*(1.-smoothstep(.039,.091,dist));
 c+=vec3(.80,.89,.87)*(.035+.055*wave)*inside;
 c+=vec3(1.,.885,.66)*bright*(.78+.22*activity);
 float glints=sin(142.*p.x+wave*1.3+t)*sin(94.*p.y+1.4*wave-t);
 c+=vec3(.106,.092,.067)*activity*pow(abs(glints),4.)*(1.-contact);
 c+=vec3(.17,.115,.043)*activity*highlight;
 ALBEDO=c*light_level;
 ALPHA=clamp(.68+.094*serving-.39*inside+.18*ed+.37*bright,.27,.96);
}
