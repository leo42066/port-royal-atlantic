shader_type spatial;
render_mode blend_mix, specular_disabled, cull_disabled, depth_draw_never;
void fragment() {
	vec2 q = UV;
	float edge = min(min(q.x, 1.0 - q.x), min(q.y, 1.0 - q.y));
	float grime = 1.0 - smoothstep(0.009, 0.055, edge);
	float waviness = sin(q.y * 15.0 + sin(q.x * 13.0)) * 0.017 + sin(q.x * 30.0 - q.y * 7.0) * 0.009;
	NORMAL = normalize(NORMAL + TANGENT * waviness);
	float grazing = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 3.0);
	ALBEDO = mix(vec3(0.30, 0.35, 0.34), vec3(0.17, 0.105, 0.048), grime);
	ROUGHNESS = 0.16 + 0.24 * grime;
	SPECULAR = 0.0;
	ALPHA = 0.032 + 0.23 * grazing + 0.18 * grime;
}
