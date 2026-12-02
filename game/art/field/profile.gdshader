shader_type spatial;
render_mode cull_disabled;
uniform sampler2D plant_color : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D plant_normal : filter_linear_mipmap, repeat_disable;
varying flat vec3 frames;

void vertex() {
	vec3 toward = INV_VIEW_MATRIX[3].xyz - MODEL_MATRIX[3].xyz;
	// Directional shadow maps use an orthographic light camera.
	if (PROJECTION_MATRIX[3][3] > 0.5) toward = INV_VIEW_MATRIX[2].xyz;
	vec2 local = vec2(dot(toward, normalize(MODEL_MATRIX[0].xyz)), dot(toward, normalize(MODEL_MATRIX[2].xyz)));
	float angle = atan(local.x, local.y);
	float view_index = fract(angle / TAU + 1.0) * 8.0;
	float current = floor(view_index);
	frames = vec3(current, mod(current + 1.0, 8.0), fract(view_index));
	vec3 right = vec3(cos(angle), 0.0, -sin(angle));
	VERTEX = right * VERTEX.x + vec3(0.0, VERTEX.y, 0.0);
}

vec2 frame_uv(float frame, vec2 uv) {
	return (vec2(mod(frame,4.0),floor(frame/4.0)) + clamp(uv,vec2(0.002),vec2(0.998))) / vec2(4.0,2.0);
}

void fragment() {
	vec2 first = frame_uv(frames.x, UV);
	vec2 second = frame_uv(frames.y, UV);
	vec4 a = texture(plant_color,first);
	vec4 b = texture(plant_color,second);
	float weight_a = a.a * (1.0-frames.z);
	float weight_b = b.a * frames.z;
	float coverage = weight_a + weight_b;
	if (coverage < 0.32) discard;
	// Match the baked canopy exposure to the lit Arbor mesh at the LOD change.
	vec3 scale = vec3(0.48, 0.56, 0.66);
	ALBEDO = (a.rgb*weight_a+b.rgb*weight_b) / coverage * (OUTPUT_IS_SRGB ? scale : pow(scale,vec3(2.2)));
	vec3 n = texture(plant_normal,first).rgb*weight_a + texture(plant_normal,second).rgb*weight_b;
	n = n * (2.0/coverage)-1.0;
	NORMAL = normalize(mat3(VIEW_MATRIX) * MODEL_NORMAL_MATRIX * normalize(n + vec3(0.0001)));
	ROUGHNESS = 0.88;
	SPECULAR = 0.12;
}
