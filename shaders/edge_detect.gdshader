shader_type spatial;
// Exact port of AGM EdgeDetection (EdgeDetect_BeforeTransparent, mode = TriangleDepthNormals)
// from Game_PostProcessing_Profile.asset:
//   sensitivityDepth = 1.15, sensitivityNormals = 1.0, sampleDist = 2.0,
//   edgesColor = (0, 0, 1, 1) (electric neon blue outlines).
render_mode unshaded, fog_disabled, depth_draw_never, depth_test_disabled, cull_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D normal_roughness_tex : hint_normal_roughness_texture, filter_nearest;

uniform float sensitivity_depth = 1.15;
uniform float sensitivity_normals = 1.0;
uniform float sample_dist = 2.0;
uniform vec4 edges_color : source_color = vec4(0.0, 0.0, 1.0, 1.0);
uniform float edges_only = 0.0;
uniform vec4 edges_only_bg_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float linear_depth(vec2 uv, mat4 inv_proj) {
	float raw = texture(depth_tex, uv).r;
	// Reverse-Z in Godot 4.3+: skybox/far plane has raw depth ~0.0.
	if (raw <= 0.00001) {
		return 10000.0;
	}
	vec4 view = inv_proj * vec4(uv * 2.0 - 1.0, raw, 1.0);
	return -view.z / view.w;
}

vec3 view_normal(vec2 uv) {
	return normalize(texture(normal_roughness_tex, uv).xyz * 2.0 - 1.0);
}

// Port of Unity AGM EdgeDetection CheckSame(centerNormal, centerDepth, sampleNormal, sampleDepth)
float check_same(vec3 n1, float d1, vec3 n2, float d2) {
	vec3 ndiff = abs(n1 - n2) * sensitivity_normals;
	float is_same_normal = step(ndiff.x + ndiff.y + ndiff.z, 0.15);

	float ddiff = abs(d1 - d2) * sensitivity_depth;
	float is_same_depth = step(ddiff, 0.08 * min(d1, d2) + 0.05);

	return is_same_normal * is_same_depth;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 texel = 1.0 / VIEWPORT_SIZE;
	vec3 original = texture(screen_tex, uv).rgb;

	float raw_c = texture(depth_tex, uv).r;
	vec2 uv1 = clamp(uv + texel * vec2(sample_dist, sample_dist), vec2(0.0), vec2(1.0));
	vec2 uv2 = clamp(uv + texel * vec2(-sample_dist, sample_dist), vec2(0.0), vec2(1.0));
	vec2 uv3 = clamp(uv + texel * vec2(sample_dist, -sample_dist), vec2(0.0), vec2(1.0));
	vec2 uv4 = clamp(uv + texel * vec2(-sample_dist, -sample_dist), vec2(0.0), vec2(1.0));

	float d_c = linear_depth(uv, INV_PROJECTION_MATRIX);
	float d1 = linear_depth(uv1, INV_PROJECTION_MATRIX);
	float d2 = linear_depth(uv2, INV_PROJECTION_MATRIX);
	float d3 = linear_depth(uv3, INV_PROJECTION_MATRIX);
	float d4 = linear_depth(uv4, INV_PROJECTION_MATRIX);

	// Skip pure skybox interiors (all samples at sky depth).
	if (raw_c <= 0.00001 && d1 > 9000.0 && d2 > 9000.0 && d3 > 9000.0 && d4 > 9000.0) {
		ALBEDO = mix(original, edges_only_bg_color.rgb, edges_only);
	} else {
		vec3 n_c = view_normal(uv);
		vec3 n1 = view_normal(uv1);
		vec3 n2 = view_normal(uv2);

		float edge = 1.0;
		edge *= check_same(n_c, d_c, n1, d1);
		edge *= check_same(n_c, d_c, n2, d2);
		// Also test silhouette against sky on opposite diagonals so top wall edges stay crisp.
		if (raw_c <= 0.00001) {
			edge *= step(9000.0, d3) * step(9000.0, d4);
		}

		vec3 base_col = mix(original, edges_only_bg_color.rgb, edges_only);
		// Mix electric blue outline on detected edges (1.0 - edge = edge strength).
		ALBEDO = mix(edges_color.rgb, base_col, edge);
	}
}
