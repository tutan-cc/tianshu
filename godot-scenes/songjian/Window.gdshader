shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
uniform sampler2D behind : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D outside : source_color, filter_linear_mipmap;
uniform bool rib;
varying vec3 W;
varying vec3 N;
void vertex(){
 W=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 N=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
 vec3 v=normalize(CAMERA_POSITION_WORLD-W);
 float f=pow(1.-abs(dot(v,N)),3.);
 float wave=sin((W.x+W.z)*228.);
 vec2 u=SCREEN_UV;
 if(rib){u.x+=wave*.009;}
 vec3 env=textureLod(behind,u,rib?4.45:0.0).rgb;
 vec2 p=vec2(.552+.075*sin(2.08*v.x+.654*W.x),.401-.355*clamp((W.y-.904)*.485-.32*v.y,.0,1.));
 vec3 tree=texture(outside,p).rgb;
 if(W.x< -2.085){tree=texture(outside,vec2(.459+.167*clamp((-W.x-2.09)/2.606,0.,1.),clamp((2.823-W.y)*.219,.034,.552))).rgb;}
 if(CAMERA_POSITION_WORLD.z<.06 && W.z>-.05 && (W.x< -2.09 || W.x>2.46)){
  env=mix(env,tree,clamp((W.y-.10)*1.96,.0,.88));
 }
 vec3 c=mix(env,tree,(W.z>-.06?.161:.044)+f*.17);
 if(rib){c=c*.771+vec3(.076,.067,.059)+wave*.026;}
 if(CAMERA_POSITION_WORLD.z>.247 && W.z>-.1){vec2 q=vec2(.549+.084*sin(W.x*.91+v.x*2.2),.39-.332*clamp((W.y-1.46)*.78,0.,1.));vec3 sky=texture(outside,q).rgb;c=mix(c,sky,.427*smoothstep(1.49,2.83,W.y));}
 ALBEDO=c;
 ALPHA=.989;
}
