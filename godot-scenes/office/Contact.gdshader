shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, depth_test_disabled, blend_mul;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform bool reference_samples=false;
void vertex(){
 POSITION=vec4(VERTEX.xy,1.,1.);
}
vec3 pos_at(vec2 uv, mat4 inv){
 float d=textureLod(depth_tex,uv,0.).r;
 // Symmetric perspective, Compatibility renderer. Preserve the exact depth mapping.
 vec2 xy=(uv*2.-1.)*vec2(inv[0][0],inv[1][1]);
 return vec3(xy,inv[3][2])/(inv[2][3]*(d*2.-1.)+inv[3][3]);
}
void fragment(){
 vec3 p=pos_at(SCREEN_UV,INV_PROJECTION_MATRIX);
 vec3 dx=dFdx(p);
 vec3 dy=dFdy(p);
 vec3 n=cross(dx,dy);
 float fwidth_z=(abs(dx.z)+abs(dy.z))/max(.0008,-p.z);
 float edge_fade=1.-smoothstep(.004,.017,fwidth_z);
 n*=inversesqrt(max(1e-24,dot(n,n)));
 if(dot(n,p)>0.)n=-n;
 float radius=clamp(.087*PROJECTION_MATRIX[1][1]*VIEWPORT_SIZE.y/max(-p.z,.08),4.,56.);
 float occ=0.;
 float second=reference_samples?1.:1.-smoothstep(1.1,2.48,-p.z);
 int budget=second>.0?16:8;
 float far_flat=reference_samples?0.:smoothstep(2.55,4.15,-p.z)*(1.-smoothstep(.0009,.0035,fwidth_z));
 if(far_flat>.995)budget=4;
 if(edge_fade<=.001)budget=0;
 // Sample deterministic directions in camera space. No time noise while walking.
 vec2 dir=vec2(.9689124,.247404);
 for(int i=0;i<budget;i++){
  dir=mat2(vec2(-.7373689,.6754903),vec2(-.6754903,-.7373689))*dir;
  float ring=reference_samples?(float(i)+1.):(float(i%8)*2.+(i<8?1.:2.));
  if(i<8)ring=mix(ring,float((i*5+1)%8)*2.+1.,far_flat);
  vec2 uv=SCREEN_UV+round(dir*(ring*.0625*radius))/VIEWPORT_SIZE;
  vec3 delta=pos_at(uv,INV_PROJECTION_MATRIX)-p;
  float dist=length(delta);
  float a=clamp((dot(delta,n)-.0029)/max(dist,.001)-.057,0.,1.);
  occ+=a*(1.-smoothstep(.046,.285,dist))*(i<8?1.:second);
  if(i==3 && budget==4 && occ>.008)budget=8;
 }
 ALBEDO=vec3(1.-min(.173,occ*(budget==4?.18:.09)/(1.+second))*edge_fade);
 ALPHA=1.;
}
