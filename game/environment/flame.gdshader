shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float flutter = 0.0;
void vertex() {
	float tip = smoothstep(0.22, 1.0, UV.y);
	float draft=sin(flutter*5.41+1.2*sin(flutter*2.3));
	VERTEX.x+=tip*(.0032*draft+.0017*sin(flutter*11.4));
	VERTEX.y+=tip*(.0052*draft+.0021*sin(flutter*13.11));
	VERTEX.z+=tip*.0021*sin(flutter*7.83);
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
