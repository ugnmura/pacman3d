shader_type spatial;
// Clean minimal architectural matte shader with subtle infinite-resolution
// micro-grain, procedural screen-space bump, whisper-thin hairline slab joints,
// and quiet per-tile tonal variation (zero neon clutter, zero blurry bitmaps).

uniform vec4 wall_color : source_color = vec4(0.24, 0.255, 0.29, 1.0);
uniform vec4 floor_color : source_color = vec4(0.145, 0.155, 0.185, 1.0);
uniform vec4 roof_color : source_color = vec4(0.18, 0.19, 0.22, 1.0);
uniform float power_mode : hint_range(0.0, 1.0) = 0.0;
uniform float tile_size = 2.0;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

float fbm(vec2 p) {
	const mat2 rot = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = rot * p * 2.07 + vec2(17.3, 9.1);
		a *= 0.5;
	}
	return v;
}

// Anti-aliased hairline groove at periodic integer coordinates
float hairline(float coord, float width_world) {
	float d = abs(fract(coord + 0.5) - 0.5);
	float fw = max(fwidth(coord), 0.0008);
	return 1.0 - smoothstep(width_world, width_world + fw * 1.5, d);
}

void fragment() {
	vec2 uv_w;
	vec2 cell_id;
	float seam = 0.0;
	float micro = 0.0;
	float macro = 0.0;

	if (v_world_normal.y > 0.85 && v_world_pos.y < 0.2) {
		// Floor: matte architectural slate slabs with fine stone grain & hairline joints
		uv_w = v_world_pos.xz;
		vec2 tile_uv = uv_w / tile_size;
		cell_id = floor(tile_uv);
		float s_major = max(hairline(tile_uv.x, 0.006), hairline(tile_uv.y, 0.006));
		float s_minor = max(hairline(tile_uv.x * 2.0, 0.003), hairline(tile_uv.y * 2.0, 0.003)) * 0.45;
		seam = clamp(s_major + s_minor, 0.0, 1.0);

		macro = fbm(uv_w * 0.85);
		micro = fbm(uv_w * 6.5);
		float slab_var = (hash21(cell_id) - 0.5) * 0.045;

		vec3 col = floor_color.rgb * (0.90 + 0.20 * macro + slab_var) * (0.95 + 0.10 * micro);
		col *= (1.0 - seam * 0.28);
		ALBEDO = col;
		ROUGHNESS = clamp(0.54 + (macro - 0.5) * 0.22 + (micro - 0.5) * 0.12 + seam * 0.22, 0.34, 0.88);
		METALLIC = 0.06;

		// Analytical finite-difference normal perturbation (zero triangle-seam artifacts)
		float eps = 0.015;
		float h0 = (micro - 0.5) * 0.20 + (macro - 0.5) * 0.10 - seam * 0.30;
		float hx = (fbm((uv_w + vec2(eps, 0.0)) * 6.5) - 0.5) * 0.20 + (fbm((uv_w + vec2(eps, 0.0)) * 0.85) - 0.5) * 0.10;
		float hz = (fbm((uv_w + vec2(0.0, eps)) * 6.5) - 0.5) * 0.20 + (fbm((uv_w + vec2(0.0, eps)) * 0.85) - 0.5) * 0.10;
		vec3 wn = normalize(vec3((h0 - hx) * 1.4, 1.0, (h0 - hz) * 1.4));
		NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	} else if (v_world_normal.y > 0.85) {
		// Flat top roof cap of walls
		uv_w = v_world_pos.xz;
		macro = fbm(uv_w * 1.1);
		ALBEDO = roof_color.rgb * (0.92 + 0.16 * macro);
		ROUGHNESS = 0.74;
		METALLIC = 0.02;
	} else if (v_world_normal.y > 0.45) {
		// 45-degree beveled architectural wall crown catching skylight & sun
		uv_w = v_world_pos.xz;
		macro = fbm(uv_w * 1.2);
		micro = fbm(uv_w * 9.0);
		vec3 col = wall_color.rgb * 1.12 * (0.94 + 0.12 * macro) * (0.97 + 0.06 * micro);
		ALBEDO = mix(col, col * vec3(1.08, 0.96, 0.90), power_mode);
		ROUGHNESS = clamp(0.46 + (micro - 0.5) * 0.14, 0.32, 0.68);
		METALLIC = 0.08;
	} else {
		// Walls: smooth poured architectural concrete/slate panels with subtle grain,
		// hairline vertical tile joints, quiet skirting line, and gentle floor-base AO
		float horiz = (abs(v_world_normal.x) > 0.5) ? v_world_pos.z : v_world_pos.x;
		uv_w = vec2(horiz, v_world_pos.y);
		float tile_x = horiz / tile_size;
		float h_norm = clamp(v_world_pos.y / tile_size, 0.0, 1.0);
		cell_id = vec2(floor(tile_x), abs(v_world_normal.x) > 0.5 ? 1.0 : 2.0);

		float v_joint = hairline(tile_x, 0.0055);
		// Subtle lower skirting groove (real 3D bevel forms the upper crown)
		float h_bot = 1.0 - smoothstep(0.005, 0.011, abs(h_norm - 0.12));
		seam = clamp(v_joint + h_bot * 0.65, 0.0, 1.0);

		macro = fbm(uv_w * 0.9 + vec2(cell_id.y * 5.0));
		micro = fbm(uv_w * 7.5);
		float fine = vnoise(uv_w * 28.0);
		float panel_var = (hash21(cell_id) - 0.5) * 0.05;
		float base_ao = mix(0.78, 1.0, smoothstep(0.0, 0.16, h_norm));

		vec3 col = wall_color.rgb * base_ao;
		col *= (0.90 + 0.20 * macro + panel_var);
		col *= (0.95 + 0.08 * micro + 0.04 * (fine - 0.5));
		col *= (1.0 - seam * 0.26);
		ALBEDO = mix(col, col * vec3(1.06, 0.96, 0.92), power_mode);
		ROUGHNESS = clamp(0.62 + (macro - 0.5) * 0.24 + (micro - 0.5) * 0.14 + seam * 0.20, 0.40, 0.92);
		METALLIC = 0.05;

		// Analytical finite-difference micro-bump in world space (zero diagonal seam artifacts)
		float eps = 0.015;
		float h0 = (micro - 0.5) * 0.22 + (fine - 0.5) * 0.08 + (macro - 0.5) * 0.10;
		float hh = (fbm((uv_w + vec2(eps, 0.0)) * 7.5) - 0.5) * 0.22 + (vnoise((uv_w + vec2(eps, 0.0)) * 28.0) - 0.5) * 0.08 + (fbm((uv_w + vec2(eps, 0.0)) * 0.9 + vec2(cell_id.y * 5.0)) - 0.5) * 0.10;
		float hv = (fbm((uv_w + vec2(0.0, eps)) * 7.5) - 0.5) * 0.22 + (vnoise((uv_w + vec2(0.0, eps)) * 28.0) - 0.5) * 0.08 + (fbm((uv_w + vec2(0.0, eps)) * 0.9 + vec2(cell_id.y * 5.0)) - 0.5) * 0.10;
		vec3 t_horiz = (abs(v_world_normal.x) > 0.5) ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
		vec3 wn = normalize(v_world_normal + t_horiz * ((h0 - hh) * 1.6) + vec3(0.0, 1.0, 0.0) * ((h0 - hv) * 1.6));
		NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	}
}
