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
 vec2 dir=vec2(.824,.566);
 for(int i=0;i<4;i++){
  vec2 uv=SCREEN_UV+round(dir*radius*(.22+.169*float(i)))/VIEWPORT_SIZE;
  vec3 delta=pos_at(uv,INV_PROJECTION_MATRIX)-p;
  float d2=dot(delta,delta);
  float a=clamp((dot(delta,n)-.0029)*inversesqrt(max(.000001,d2))-.061,0.,1.);
  occ+=a*(1.-smoothstep(.0015,.055,d2));
  dir=vec2(-dir.y,dir.x);
 }
 ALBEDO=vec3(1.-min(.155,occ*.15)*edge_fade);
 ALPHA=1.;
}
