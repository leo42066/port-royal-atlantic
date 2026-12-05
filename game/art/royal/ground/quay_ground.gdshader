shader_type spatial;
render_mode cull_disabled;
global uniform vec3 chart_origin;
#include "res://shaders/rain_surface.gdshaderinc"

uniform sampler2D color_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
// Linear channels hold occlusion, dry roughness, and measured surface height.
uniform sampler2D surface_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float uv_scale = 1.0;
uniform float relief_strength = 0.8;
uniform float water_retention = 0.9;
uniform bool gravel_lane = false;
uniform sampler2D lane_margin : hint_default_white, filter_linear_mipmap, repeat_disable;
varying vec2 harbor_local;
varying vec3 world_position;
varying vec3 geometric_up;

void vertex() {
	harbor_local = VERTEX.xz;
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz+chart_origin.xyz;
	geometric_up = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec2 uv = UV * uv_scale;
	if (gravel_lane) {
		// Distances in metres to the road verge, baked from the editable city plan.
		vec2 margin_uv = (harbor_local - vec2(-488.0, -360.0)) / vec2(456.0, 712.0);
		float margin = texture(lane_margin, margin_uv).r;
		float irregular_edge = 0.08 + 0.48 * ground_noise(harbor_local * 0.85)
			+ 0.14 * ground_noise(harbor_local * 6.0);
		if (margin < irregular_edge) { discard; }
	}
	vec3 surface = texture(surface_map, uv).rgb;
	ALBEDO = texture(color_map, uv).rgb * tint.rgb;
	ROUGHNESS = surface.g;
	SPECULAR = 0.45;
	AO = surface.r;

	// Port Royal's baked paving uses planar UVs. Recover their directions even
	// where older serialized meshes carry a fallback tangent.
	vec3 dp_x = dFdx(VERTEX);
	vec3 dp_y = dFdy(VERTEX);
	vec2 duv_x = dFdx(uv);
	vec2 duv_y = dFdy(uv);
	vec3 n = normalize(NORMAL);
	vec3 across_y = cross(dp_y, n);
	vec3 across_x = cross(n, dp_x);
	vec3 t = across_y * duv_x.x + across_x * duv_y.x;
	vec3 b = across_y * duv_x.y + across_x * duv_y.y;
	float inv_scale = inversesqrt(max(max(dot(t,t), dot(b,b)), 1e-16));
	vec2 slopes = texture(normal_map, uv).rg * 2.0 - 1.0;
	float nz = sqrt(max(1.0 - dot(slopes,slopes), 0.0001));
	NORMAL = normalize(n * nz + (t * slopes.x - b * slopes.y) * inv_scale * relief_strength);
	// Preserve the dry crests while low joints wet first. Roof masking, rainfall,
	// standing water, and ripples still come from the game's weather fields.
	float retention = water_retention * clamp(1.0 + (0.5 - surface.b) * 1.15, 0.55, 1.45);
	float pool = wet_ground(world_position, normalize(geometric_up), retention,
		(CAMERA_POSITION_WORLD+chart_origin), mat3(VIEW_MATRIX), ALBEDO, ROUGHNESS, SPECULAR, NORMAL);
	AO = mix(AO, 1.0, pool);
}
