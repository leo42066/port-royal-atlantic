shader_type spatial;
render_mode cull_disabled;
uniform sampler2D silhouettes : source_color,filter_linear_mipmap,repeat_disable;
varying flat float kind;
void vertex(){
	kind=floor(INSTANCE_CUSTOM.r*15.+.5);
	float size=length(MODEL_MATRIX[1].xyz);
	vec3 pos=MODEL_MATRIX[3].xyz;
	vec3 to_eye=normalize(vec3(CAMERA_POSITION_WORLD.x-pos.x,0.,CAMERA_POSITION_WORLD.z-pos.z));
	vec3 right=vec3(to_eye.z,0.,-to_eye.x);
	mat4 card=mat4(vec4(right*size,0.),vec4(0.,size,0.,0.),vec4(to_eye*size,0.),vec4(pos,1.));
	MODELVIEW_MATRIX=VIEW_MATRIX*card;
	MODELVIEW_NORMAL_MATRIX=mat3(VIEW_MATRIX)*mat3(vec3(right),vec3(0.,1.,0.),to_eye);
}
void fragment(){
	vec2 cell=vec2(mod(kind,4.),floor(kind/4.));
	vec4 c=texture(silhouettes,(cell+clamp(UV,vec2(.006),vec2(.994)))/vec2(4.,3.));
	ALBEDO=c.rgb*.74;ALPHA=c.a;ALPHA_SCISSOR_THRESHOLD=.28;ROUGHNESS=.92;SPECULAR=.08;
	BACKLIGHT=c.rgb*.28;
}
