shader_type spatial;
render_mode cull_disabled;
uniform sampler2D palette : source_color, filter_nearest, repeat_disable;
uniform sampler2D wood : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D stone : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D plaster : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D cloth : source_color,filter_linear_mipmap,repeat_enable;
varying vec3 at;
varying vec3 direction;
void vertex(){at=VERTEX;direction=NORMAL;}
void fragment(){
	vec3 ax=abs(direction);
	vec2 texcoord=ax.y>.66 ? at.xz : (ax.x>ax.z ? vec2(at.z,-at.y) : vec2(at.x,-at.y));
	int layer=int(floor(UV.y*128./24.));
	vec3 base=texture(palette,UV).rgb;
	float grain=1.;
	if(layer==0){grain=.57+dot(texture(wood,texcoord*vec2(.28,.49)).rgb,vec3(.23,.64,.13))*2.9;}
	else if(layer==1){grain=.72+texture(stone,texcoord*.47).r*1.4;}
	else if(layer==2){grain=.77+texture(plaster,texcoord*.7).r*.53;}
	else if(layer==4){grain=.70+texture(cloth,texcoord*1.2).r*.63;}
	if(layer==5){grain=.95+.025*sin(at.y*333.)+.025*sin(at.y*176.+at.x*.88);}
	ALBEDO=base*clamp(grain,.55,1.40);
	ROUGHNESS=layer==3 ? .36 : (layer==5 ? .47 : .84);SPECULAR=layer==3 ? .48 : .23;
}
