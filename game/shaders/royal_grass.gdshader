shader_type spatial;
render_mode cull_disabled;
global uniform vec3 sgt_wind_direction;
global uniform float sgt_wind_strength;
varying float rise;
varying float tint;
void vertex(){
	rise=UV.y;tint=UV.x;
	vec3 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vec3 sway=sgt_wind_direction*(sin(dot(world.xz,vec2(.23,.16))+TIME*1.5)*.070+.035)*sgt_wind_strength*rise*rise;
	VERTEX+=transpose(MODEL_NORMAL_MATRIX)*sway;
}
void fragment(){
	vec3 root=vec3(.060,.075,.031);
	vec3 tip=mix(vec3(.13,.19,.071),vec3(.31,.28,.14),tint*tint);
	ALBEDO=mix(root,tip,.18+.82*rise);
	BACKLIGHT=tip*.62;ROUGHNESS=.88;SPECULAR=.14;
}
