shader_type canvas_item;
render_mode unshaded;
uniform int style=0;
uniform float late=0.;
uniform sampler2D scene : hint_screen_texture,filter_linear,repeat_disable;
void fragment(){
 vec2 uv=SCREEN_UV;
 vec3 raw=texture(scene,uv).rgb;
 float y=dot(raw,vec3(.2126,.7152,.0722));
 vec3 high=vec3(1.013,1.002,.989);
 if(style==0)high=vec3(1.012,1.004,1.);
 if(style==1)high=vec3(.997,1.003,1.018);
 if(style==2)high=vec3(1.034,1.01,.992);
 if(style==3)high=vec3(1.029,.995,.964);
 vec3 c=(raw-.42)*(style==4?1.024:1.058)+.428;
 c*=high;
 c+=vec3(.004,.009,.016)*(1.-smoothstep(.05,.38,y));
 c-=max(c-.855,vec3(.0))*.18;
 float lamp=smoothstep(.57,.982,y);
 vec3 moody=mix(vec3(.42,.485,.65),vec3(1.04,.82,.603),lamp);
 if(style==3 || style==2)moody=mix(vec3(.62,.49,.44),vec3(1.12,.867,.57),lamp);
 c=mix(c,c*moody+vec3(.014,.014,.026),late);
 vec2 q=uv-.5;
 COLOR=vec4(c*(1.012-dot(q,q)*.104),1.);
}
