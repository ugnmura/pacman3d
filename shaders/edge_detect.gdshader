shader_type spatial;
// Subtle architectural depth+normal crease accent (grounded ink-slate edges,
// NOT bright neon wireframe lines). Keeps silhouettes sharp while letting real
// PBR wall & floor textures shine.
render_mode unshaded, fog_disabled, depth_draw_never, depth_test_disabled, cull_disabled;

// The browser build uses the Compatibility renderer, which has no
// normal/roughness buffer: there the outline pass draws nothing.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	discard;
}
#else
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D normal_roughness_tex : hint_normal_roughness_texture, filter_nearest;

uniform float sensitivity_depth = 1.1;
uniform float sensitivity_normals = 0.75;
uniform float sample_dist = 1.0;
uniform vec4 edges_color : source_color = vec4(0.04, 0.05, 0.08, 1.0);
uniform float edge_strength : hint_range(0.0, 1.0) = 0.30;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float linear_depth(vec2 uv, mat4 inv_proj) {
	float raw = texture(depth_tex, uv).r;
	if (raw <= 0.00001) {
		return 10000.0;
	}
	vec4 view = inv_proj * vec4(uv * 2.0 - 1.0, raw, 1.0);
	return -view.z / view.w;
}

vec3 view_normal(vec2 uv) {
	return normalize(texture(normal_roughness_tex, uv).xyz * 2.0 - 1.0);
}

float check_same(vec3 n1, float d1, vec3 n2, float d2) {
	vec3 ndiff = abs(n1 - n2) * sensitivity_normals;
	float is_same_normal = step(ndiff.x + ndiff.y + ndiff.z, 0.28);

	float ddiff = abs(d1 - d2) * sensitivity_depth;
	float is_same_depth = step(ddiff, 0.10 * min(d1, d2) + 0.08);

	return is_same_normal * is_same_depth;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 texel = 1.0 / VIEWPORT_SIZE;
	vec3 original = texture(screen_tex, uv).rgb;

	float raw_c = texture(depth_tex, uv).r;
	vec2 uv1 = clamp(uv + texel * vec2(sample_dist, sample_dist), vec2(0.0), vec2(1.0));
	vec2 uv2 = clamp(uv + texel * vec2(-sample_dist, sample_dist), vec2(0.0), vec2(1.0));

	float d_c = linear_depth(uv, INV_PROJECTION_MATRIX);
	float d1 = linear_depth(uv1, INV_PROJECTION_MATRIX);
	float d2 = linear_depth(uv2, INV_PROJECTION_MATRIX);

	if (raw_c <= 0.00001 && d1 > 9000.0 && d2 > 9000.0) {
		ALBEDO = original;
	} else {
		vec3 n_c = view_normal(uv);
		vec3 n1 = view_normal(uv1);
		vec3 n2 = view_normal(uv2);

		float edge = check_same(n_c, d_c, n1, d1) * check_same(n_c, d_c, n2, d2);
		float dist_fade = clamp(1.0 - (min(d_c, min(d1, d2)) - 12.0) / 26.0, 0.15, 1.0);
		float amt = (1.0 - edge) * edge_strength * dist_fade;
		ALBEDO = mix(original, edges_color.rgb, amt);
	}
}
#endif
