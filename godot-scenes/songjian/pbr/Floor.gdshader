shader_type spatial;
render_mode cull_disabled,ambient_light_disabled,shadows_disabled,fog_disabled,diffuse_burley,specular_schlick_ggx;
uniform sampler2D base_map:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D normal_map:filter_linear_mipmap,repeat_enable;
uniform sampler2D orm_map:filter_linear_mipmap,repeat_enable;
uniform vec2 metres;
uniform sampler2D mirror_tex:filter_linear,repeat_disable;
uniform vec2 pixel;
uniform float reflection_gain=1.;
uniform vec3 room_lights=vec3(1.);
uniform float level=1.;
varying vec3 w;
varying vec3 color;
void vertex(){
 w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 color=COLOR.rgb;
}
void fragment(){
 vec3 v=normalize(CAMERA_POSITION_WORLD-w);
 vec2 pt=vec2(w.x,.025-w.z)/vec2(.849,.874);
 vec2 tile=floor(pt);
 vec2 edge=min(fract(pt),1.-fract(pt))*vec2(.849,.874);
 vec2 st=w.xz/metres+fract(tile*mat2(vec2(.345,.788),vec2(.821,.275)));
 vec2 dx=dFdx(w.xz/metres),dy=dFdy(w.xz/metres);
 vec3 albedo=textureGrad(base_map,st,dx,dy).rgb;
 vec3 orm=textureGrad(orm_map,st,dx,dy).rgb;
 vec2 bump=textureGrad(normal_map,st,dx,dy).rg*2.-1.;
 float polish=fract(dot(tile,vec2(.6548,.4193)));
 float dist_edge=min(edge.x,edge.y);
 float lip=(1.-smoothstep(.0013,.0044,dist_edge))*(1.-smoothstep(.001,.006,max(fwidth(w.x),fwidth(w.z))));
 vec2 bevel=(fract(pt)-.5)*vec2(1.,-1.)*step(edge,edge.yx);
 float rough=clamp(orm.g+.028*(polish-.5)+lip*.17,.19,.69);
 vec3 n=normalize(vec3(bump.x*.52+.105*lip*bevel.x,1.,bump.y*.52+.105*lip*bevel.y));
 float nv=max(0.,dot(n,v));
 float ao=orm.r;
 vec2 uv=vec2(SCREEN_UV.x,1.-SCREEN_UV.y);
 float range_to_eye=distance(CAMERA_POSITION_WORLD,w);
 uv+=n.xz*min(.21,.033*range_to_eye);
 vec2 footprint=pixel*(.42+2.12*rough+min(1.4,.095*range_to_eye));
 vec3 spec=texture(mirror_tex,uv).rgb*.24;
 spec+=(texture(mirror_tex,uv+vec2(footprint.x,0.)).rgb+texture(mirror_tex,uv-vec2(footprint.x,0.)).rgb)*.19;
 spec+=(texture(mirror_tex,uv+vec2(0.,footprint.y)).rgb+texture(mirror_tex,uv-vec2(0.,footprint.y)).rgb)*.19;
 // The mirror is low-pass filtered in radiance space. Decouple lamps from the diffuse bounce.
 vec3 env=spec*spec;
 // Recover warm practicals without turning the cooler TV reflection into a light source.
 float warm=smoothstep(.012,.117,spec.r-spec.b);
 env*=1.28+(.32+3.76*warm)*smoothstep(.547,.932,spec.r);
 float fresnel=.058+.805*pow(1.-nv,4.);
 float sharp=1.-smoothstep(.165,.58,rough);
 float zone=1.;
 if(w.x>1.06 && w.z< -4.02){zone=w.z< -8.04?room_lights.y:room_lights.x;}
 if(w.x< -1.06 && w.z< -5.67 && w.z> -9.69){zone=room_lights.z;}
 float occl=.87+.13*smoothstep(.0,.59,distance(w.xz,CAMERA_POSITION_WORLD.xz));
 float reflectivity=clamp(reflection_gain*fresnel*(1.08+1.12*sharp)*smoothstep(.005,.28,color.r),0.,.54);
 vec3 base=color*albedo/.79*occl*(1.-lip*.08);
 vec3 outgoing=base*base*(1.-reflectivity)+env*reflectivity;
 ALBEDO=albedo*vec3(.72,.64,.55);
 NORMAL=normalize((VIEW_MATRIX*vec4(n,0.)).xyz);
 AO=ao;
 ROUGHNESS=rough;
 METALLIC=orm.b;
 SPECULAR=.55;
 EMISSION=zone*level*sqrt(max(vec3(.0001),outgoing*ao));
}
