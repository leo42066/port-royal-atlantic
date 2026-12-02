shader_type spatial;
render_mode cull_disabled;
global uniform vec3 sgt_wind_direction;
global uniform float sgt_wind_strength;
uniform sampler2D sprays : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
varying vec3 colour;
void vertex(){
	vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	float tip=1.-fract(UV.y*2.);
	float flex=tip*tip*max(0.,VERTEX.y)*.015;
	float gust=sin(dot(p.xz,vec2(.23,.12))+TIME*1.4)+.31*sin(p.x*.58-TIME*2.1);
	VERTEX+=transpose(MODEL_NORMAL_MATRIX)*sgt_wind_direction*flex*gust*clamp(sgt_wind_strength,0.,2.);
	colour=COLOR.rgb;
}
void fragment(){
	vec4 leaf=texture(sprays,UV);
	ALBEDO=leaf.rgb*colour;ALPHA=leaf.a;ALPHA_SCISSOR_THRESHOLD=.38;
	BACKLIGHT=leaf.rgb*.25;ROUGHNESS=.72;SPECULAR=.22;
}
