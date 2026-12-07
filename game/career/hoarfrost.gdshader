shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
varying vec3 local_point;
float hash(vec2 p) { return fract(sin(dot(p,vec2(47.71,63.19)))*17831.9); }
float grain(vec2 p) {
	vec2 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.0),f.x),f.y);
}
void vertex() { local_point=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; }
void fragment() {
	vec2 xy=local_point.xz+vec2(local_point.y*.38,local_point.y);
	float rime=grain(xy*5.2)*.63+grain(xy*33.)*.24+grain(xy*135.)*.13;
	ALBEDO=mix(vec3(.27,.39,.42),vec3(.75,.84,.84),smoothstep(.26,.82,rime));
	ROUGHNESS=mix(.33,.84,rime); SPECULAR=.54;
	ALPHA=smoothstep(.17,.41,rime)*mix(.65,.96,rime);
}
