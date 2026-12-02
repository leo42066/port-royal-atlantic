shader_type spatial;
render_mode unshaded, cull_disabled;
uniform bool inner = false;
uniform float flutter = 0.0;
void vertex() {
	float tip = smoothstep(0.22, 1.0, UV.y);
	VERTEX.x += tip * (sin(flutter * 2.13) * 0.00085 + sin(flutter * 3.71) * 0.00040);
}
void fragment() {
	float h = clamp(UV.y, 0.0, 1.0);
	vec3 amber = vec3(1.0, 0.27, 0.034);
	vec3 honey = vec3(1.0, 0.55, 0.12);
	vec3 c = mix(amber, honey, sin(h * 3.14159));
	if (inner) { c = mix(vec3(1.0, 0.53, 0.11), vec3(1.0, 0.81, 0.43), smoothstep(0.0,0.65,h)); }
	ALBEDO = OUTPUT_IS_SRGB ? pow(c,vec3(0.4545)) : c;
}
