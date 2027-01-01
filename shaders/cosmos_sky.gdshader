shader_type sky;
// Realistic, atmospheric deep-space starfield & muted dusty Milky Way skybox
// (grounded cosmic night sky without garish neon saturation).

uniform vec3 zenith_color : source_color = vec3(0.012, 0.016, 0.028);
uniform vec3 horizon_color : source_color = vec3(0.042, 0.052, 0.075);
uniform vec3 dust_warm : source_color = vec3(0.18, 0.13, 0.11);
uniform vec3 dust_cool : source_color = vec3(0.09, 0.14, 0.24);
uniform float power_mode : hint_range(0.0, 1.0) = 0.0;

float hash31(vec3 p) {
	p = fract(p * vec3(443.8975, 397.2973, 491.1871));
	p += dot(p, p.yxz + 19.19);
	return fract((p.x + p.y) * p.z);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash31(i + vec3(0, 0, 0));
	float n100 = hash31(i + vec3(1, 0, 0));
	float n010 = hash31(i + vec3(0, 1, 0));
	float n110 = hash31(i + vec3(1, 1, 0));
	float n001 = hash31(i + vec3(0, 0, 1));
	float n101 = hash31(i + vec3(1, 0, 1));
	float n011 = hash31(i + vec3(0, 1, 1));
	float n111 = hash31(i + vec3(1, 1, 1));
	float nx00 = mix(n000, n100, f.x);
	float nx10 = mix(n010, n110, f.x);
	float nx01 = mix(n001, n101, f.x);
	float nx11 = mix(n011, n111, f.x);
	return mix(mix(nx00, nx10, f.y), mix(nx01, nx11, f.y), f.z);
}

float fbm(vec3 p) {
	// Rotate between octaves with an orthonormal matrix to prevent axis-aligned grid artifacts.
	const mat3 rot = mat3(
		vec3(0.00, 0.80, 0.60),
		vec3(-0.80, 0.36, -0.48),
		vec3(-0.60, -0.48, 0.64)
	);
	float v = 0.0;
	float a = 0.52;
	for (int i = 0; i < 5; i++) {
		v += a * noise3(p);
		p = rot * p * 2.04 + vec3(13.1, 7.7, 19.3);
		a *= 0.5;
	}
	return v;
}

vec3 star_layer(vec3 dir, float scale, float density, float brightness) {
	vec3 p = dir * scale;
	vec3 cell = floor(p);
	vec3 f = fract(p) - 0.5;
	float rnd = hash31(cell);
	if (rnd < density) {
		return vec3(0.0);
	}
	vec3 jitter = vec3(
		hash31(cell + 17.3) - 0.5,
		hash31(cell + 41.7) - 0.5,
		hash31(cell + 83.1) - 0.5
	) * 0.65;
	float d = length(f - jitter);
	float core = smoothstep(0.15, 0.015, d);
	float twinkle = 0.80 + 0.20 * sin(TIME * (1.4 + rnd * 2.5) + rnd * 40.0);
	float temp = hash31(cell + 129.4);
	vec3 tint = mix(vec3(0.82, 0.89, 1.0), vec3(1.0, 0.91, 0.78), temp);
	return tint * core * twinkle * brightness;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float elev = clamp(dir.y, 0.0, 1.0);

	vec3 h_col = mix(horizon_color, vec3(0.14, 0.06, 0.045), power_mode);
	vec3 z_col = mix(zenith_color, vec3(0.035, 0.015, 0.015), power_mode);
	vec3 col = mix(h_col, z_col, pow(elev, 0.52));

	// Subtle realistic Milky Way dust band across the upper sky
	vec3 gal_axis = normalize(vec3(0.35, 0.86, -0.36));
	float band = exp(-abs(dot(dir, gal_axis)) * 3.4);

	vec3 q = dir * 2.8 + vec3(TIME * 0.002, 0.0, -TIME * 0.0015);
	float n1 = fbm(q);
	float n2 = fbm(q * 2.1 + vec3(n1 * 1.4, 2.1, -n1 * 1.2));
	float dust = smoothstep(0.35, 0.82, n1) * (0.3 + 0.7 * band);
	float core_band = smoothstep(0.45, 0.85, n2) * band;
	float rift = smoothstep(0.50, 0.76, fbm(q * 3.4 + vec3(5.2))) * band;

	vec3 c_cool = mix(dust_cool, vec3(0.26, 0.10, 0.08), power_mode);
	vec3 c_warm = mix(dust_warm, vec3(0.38, 0.16, 0.07), power_mode);
	col += c_cool * dust * 0.75;
	col += c_warm * core_band * 0.85;
	col *= (1.0 - rift * 0.42);

	// Crisp realistic starfield
	float star_mask = smoothstep(-0.04, 0.16, dir.y);
	vec3 stars = vec3(0.0);
	stars += star_layer(dir, 90.0, 0.962, 1.55);
	stars += star_layer(dir, 160.0, 0.970, 1.05);
	stars += star_layer(dir, 260.0, 0.976, 0.65);
	col += stars * star_mask;

	// Subtle soft horizon haze
	float horiz_glow = exp(-abs(dir.y) * 8.0);
	vec3 glow_tint = mix(vec3(0.09, 0.12, 0.18), vec3(0.28, 0.11, 0.06), power_mode);
	col += glow_tint * horiz_glow * 0.45;

	COLOR = col;
}
