// Local box-projected image lighting, HDR packed as sqrt(radiance / 8).
// Positions are in the room prototype's frame. The third room is mirrored.
uniform sampler2D probe_map : filter_linear_mipmap,repeat_enable;
uniform vec3 probe_origin;
uniform vec3 probe_min;
uniform vec3 probe_max;
uniform vec2 prototype=vec2(1.,0.);
uniform float reflection_gain=1.;
vec3 to_room(vec3 p){
 return vec3(p.x*prototype.x,p.y,p.z+prototype.y);
}
vec3 probe_ray(vec3 p, vec3 ray){
 vec3 inv=mix(vec3(-1.),vec3(1.),step(vec3(0.),ray))/max(abs(ray),vec3(.0002));
 vec3 box_t=max((probe_min-p)*inv,(probe_max-p)*inv);
 float t=min(min(box_t.x,box_t.y),box_t.z);
 vec3 sample_dir=p-probe_origin+ray*max(.01,t);
 float in_bounds=step(.0,min(min(p.x-probe_min.x,probe_max.x-p.x),min(p.z-probe_min.z,probe_max.z-p.z)));
 return normalize(mix(ray,sample_dir,in_bounds));
}
vec3 env_radiance(vec3 p,vec3 r,float rough){
 vec3 d=probe_ray(to_room(p),vec3(r.x*prototype.x,r.yz));
 vec2 uv=vec2(.5+atan(d.x,d.z)*.159154943,.5-asin(clamp(d.y,-1.,1.))*.318309886);
 float lod=clamp(.35+8.5*rough,.35,6.85);
 float band=exp2(lod)/1024.;
 uv.y=clamp(uv.y,band,1.-band);
 vec3 c=textureLod(probe_map,uv,lod).rgb;
 return 8.*c*c;
}
// Split-sum approximation to the specular DFG integral.
vec3 env_brdf(vec3 f0,float rough,float nv){
 vec4 r=rough*vec4(-1.,-.0275,-.572,.022)+vec4(1.,.0425,1.04,-.04);
 float a=min(r.x*r.x,exp2(-9.28*nv))*r.x+r.y;
 vec2 ab=vec2(-1.04,1.04)*a+r.zw;
 return clamp(f0*ab.x+ab.y,vec3(0.),vec3(1.));
}
vec3 lamp_brdf(vec3 n,vec3 v,vec3 to_light,float rough,vec3 f0){
 float d2=max(.1,dot(to_light,to_light));
 vec3 l=to_light*inversesqrt(d2);
 float nl=clamp(dot(n,l),0.,1.);
 float nv=clamp(dot(n,v),.025,1.);
 vec3 h=normalize(l+v);
 float nh=clamp(dot(n,h),0.,1.);
 float a=max(.026,rough*rough+.005/d2);
 float a2=a*a;
 float m=nh*nh*(a2-1.)+1.;
 float distribution=.31830989*a2/max(m*m,1e-6);
 float visibility=.5/max(.001,nl*sqrt(nv*nv*(1.-a2)+a2)+nv*sqrt(nl*nl*(1.-a2)+a2));
 vec3 fresnel=mix(f0,vec3(1.),pow(1.-clamp(dot(h,v),0.,1.),5.));
 return fresnel*(nl*distribution*visibility/(d2+.18));
}
