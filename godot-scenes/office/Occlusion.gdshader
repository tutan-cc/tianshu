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
float tap(vec2 pos,mat4 inv,vec3 p,vec3 n) {
 vec3 d=pos_at(pos,inv)-p;
 float squared=dot(d,d);
 float occl=max(0.,(dot(d,n)-.0031)*inversesqrt(max(squared,.000002))-.048);
 return occl*max(0.,1.-21.*squared);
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
 if(reference_samples){
  vec2 dir=vec2(.9689124,.247404);
  for(int i=0;i<16;i++){
   dir=mat2(vec2(-.7373689,.6754903),vec2(-.6754903,-.7373689))*dir;
   occ+=tap(SCREEN_UV+round(dir*((float(i)+1.)*.0625*radius))/VIEWPORT_SIZE,INV_PROJECTION_MATRIX,p,n);
  }
  occ*=.045;
 }else{
  vec2 r=radius/VIEWPORT_SIZE;
  float a=tap(SCREEN_UV+vec2(.32,.062)*r,INV_PROJECTION_MATRIX,p,n)
         +tap(SCREEN_UV+vec2(-.13,.54)*r,INV_PROJECTION_MATRIX,p,n)
         +tap(SCREEN_UV+vec2(-.38,-.09)*r,INV_PROJECTION_MATRIX,p,n)
         +tap(SCREEN_UV+vec2(.12,-.64)*r,INV_PROJECTION_MATRIX,p,n);
  float mix_w=1.-smoothstep(1.14,1.96,-p.z);
  occ=a*.185;
  if(mix_w>0.){
   float b=tap(SCREEN_UV+vec2(.56,.43)*r,INV_PROJECTION_MATRIX,p,n)
          +tap(SCREEN_UV+vec2(.22,-.16)*r,INV_PROJECTION_MATRIX,p,n)
          +tap(SCREEN_UV+vec2(-.63,-.56)*r,INV_PROJECTION_MATRIX,p,n)
          +tap(SCREEN_UV+vec2(-.19,.205)*r,INV_PROJECTION_MATRIX,p,n);
   occ=mix(occ,(a+b)*.09,mix_w);
  }
 }
 ALBEDO=vec3(1.-min(.173,occ)*edge_fade);
 ALPHA=1.;
}
