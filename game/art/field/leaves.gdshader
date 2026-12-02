shader_type spatial;
render_mode cull_disabled;
global uniform vec3 sgt_wind_direction;
global uniform float sgt_wind_strength;
uniform sampler2D leaf_color:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D leaf_normal:hint_normal,filter_linear_mipmap,repeat_enable;
uniform vec4 tint:source_color=vec4(1.);
uniform float roughness=.82;
uniform float normal_strength=.4;
uniform float cutoff=0.;
void vertex(){
	vec3 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	float height=max(0.,VERTEX.y);
	float breeze=sin(dot(world.xz,vec2(.102,.093))+TIME*1.24)+.32*sin(world.x*.38-TIME*1.89);
	vec3 local=transpose(mat3(MODEL_MATRIX))*sgt_wind_direction;
	VERTEX+=local*(.016*min(height,3.)+.004*height)*breeze*clamp(sgt_wind_strength,0.,1.8);
}
void fragment(){
	vec4 leaf=texture(leaf_color,UV);
	if(leaf.a<cutoff)discard;
	ALBEDO=leaf.rgb*tint.rgb*COLOR.rgb;
	NORMAL_MAP=texture(leaf_normal,UV).rgb;
	NORMAL_MAP_DEPTH=normal_strength;
	BACKLIGHT=ALBEDO*.22;
	ROUGHNESS=roughness;SPECULAR=.22;
}
