shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float flutter = 0.0;
void vertex() {
	float tip = smoothstep(0.22, 1.0, UV.y);
	VERTEX.x += tip * (sin(flutter * 2.13) * 0.00085 + sin(flutter * 3.71) * 0.00040);
}
void fragment() {
	float h = clamp(UV.y, 0.0, 1.0);
	vec3 base = vec3(.09,.19,.60);
	vec3 body = vec3(1.,.57,.15);
	vec3 tip = vec3(.94,.20,.025);
	vec3 c = mix(base,body,smoothstep(0.,.24,h));
	c = mix(c,vec3(1.,.81,.48),smoothstep(.23,.42,h));
	c = mix(c,tip,smoothstep(.44,1.,h));
	ALBEDO = OUTPUT_IS_SRGB ? pow(c,vec3(.4545)) : c;
}
