shader_type canvas_item;
// Full Unity Post-Processing Stack v2 + Kino Glitch + ShockWave port matching
// Game_PostProcessing_Profile.asset & PlayerPostProcessing.cs:
//   1. Kino DigitalGlitch (blocky 64x32 noise texture + trash frame buffer + .grb color shift)
//   2. Kino AnalogGlitch (scanline jitter, vertical jump, horizontal shake, color drift)
//   3. ShockWave (focal, size, magnification, speed)
//   4. Unity PPSv2 ChromaticAberration (radial multi-tap spectral dispersion)
//   5. Unity PPSv2 ColorGrading (postExposure, colorFilter, CIE LMS WhiteBalance,
//      Lift/Gamma/Gain trackballs, Contrast, Saturation, Neutral Tonemapper)
//   6. Unity PPSv2 Vignette (intensity 0.2, smoothness 1.0)

uniform sampler2D tex : filter_linear_mipmap;
uniform sampler2D dg_noise_tex : filter_nearest;
uniform sampler2D dg_trash_tex : filter_linear;

// ShockWave (ShockWave.shader / ShockWaveRenderer.cs)
uniform float sw_focal_x : hint_range(0.0, 1.0) = 0.5;
uniform float sw_focal_y : hint_range(0.0, 1.0) = 0.5;
uniform float sw_size : hint_range(0.0, 1.0) = 0.5;             // size * 0.1
uniform float sw_magnification : hint_range(-1.0, 1.0) = -0.2;  // -mag * 0.1
uniform float sw_speed = 3.0;
uniform float sw_time = 0.0;
uniform float sw_active = 0.0;

// AnalogGlitch (AnalogGlitch.shader)
uniform float gl_scanline_jitter = 0.0;
uniform float gl_scanline_thresh = 1.0;
uniform float gl_vertical_jump_amount = 0.0;
uniform float gl_vertical_jump_time = 0.0;
uniform float gl_horizontal_shake = 0.0;
uniform float gl_color_drift_amount = 0.0;
uniform float gl_color_drift_time = 0.0;
uniform float gl_time = 0.0;

// DigitalGlitch (DigitalGlitch.shader)
uniform float dg_intensity = 0.0;
uniform float dg_has_trash = 0.0;

// Balanced filmic ColorGrading (preserves tactile concrete/metal wall detail)
uniform float post_exposure = 0.22;
uniform vec3 color_filter = vec3(1.04, 1.04, 1.05);
uniform float white_balance = -8.0;   // subtle cool space normal / +42 warm power pellet
uniform float tint = 0.0;
uniform float saturation = 8.0;       // -100..100
uniform float contrast = 6.0;         // -100..100
uniform vec4 cg_lift = vec4(0.99, 0.995, 1.0, 0.012);
uniform vec4 cg_gain = vec4(1.0, 0.98, 0.97, -0.06);

// Unity ChromaticAberration (0.2 normal / 1.0 power pellet)
uniform float chromatic_aberration = 0.2;

// Unity Vignette (intensity 0.2, smoothness 1.0)
uniform float vignette_intensity = 0.2;
uniform float vignette_smoothness = 1.0;

float nrand(float x, float y) {
	return fract(sin(dot(vec2(x, y), vec2(12.9898, 78.233))) * 43758.5453);
}

// --- Exact Kino DigitalGlitch.shader ---
vec3 sample_digital(vec2 uv) {
	if (dg_intensity <= 0.0001) {
		return texture(tex, uv).rgb;
	}
	vec4 glitch = texture(dg_noise_tex, uv);
	float thresh = 1.001 - dg_intensity * 1.001;
	float w_d = step(thresh, pow(glitch.z, 2.5));
	float w_f = step(thresh, pow(glitch.w, 2.5));
	float w_c = step(thresh, pow(glitch.z, 3.5));

	vec2 uv2 = fract(uv + glitch.xy * w_d);
	vec3 source = texture(tex, uv2).rgb;
	vec3 trash = dg_has_trash > 0.5
		? texture(dg_trash_tex, uv2).rgb
		: texture(tex, fract(uv2 + vec2(glitch.z, glitch.w) * 0.15)).rgb;
	vec3 col = mix(source, trash, w_f);
	vec3 neg = clamp(col.grb + (1.0 - dot(col, vec3(1.0))) * 0.5, 0.0, 1.0);
	return mix(col, neg, w_c);
}

// --- Exact Kino AnalogGlitch.shader (reads DigitalGlitch output) ---
vec3 sample_glitched(vec2 uv) {
	if (gl_scanline_jitter <= 0.0001 && gl_vertical_jump_amount <= 0.0001
			&& gl_horizontal_shake <= 0.0001 && gl_color_drift_amount <= 0.0001) {
		return sample_digital(uv);
	}
	float u = uv.x;
	float v = uv.y;
	float jitter = nrand(v, gl_time) * 2.0 - 1.0;
	jitter *= step(gl_scanline_thresh, abs(jitter)) * gl_scanline_jitter;
	float jump = mix(v, fract(v + gl_vertical_jump_time), gl_vertical_jump_amount);
	float shake = (nrand(gl_time, 2.0) - 0.5) * gl_horizontal_shake;
	float drift = sin(jump + gl_color_drift_time) * gl_color_drift_amount;
	vec3 src1 = sample_digital(fract(vec2(u + jitter + shake, jump)));
	vec3 src2 = sample_digital(fract(vec2(u + jitter + shake + drift, jump)));
	return vec3(src1.r, src2.g, src1.b);
}

// --- Exact Unity PPSv2 CIE LMS White Balance (Color.hlsl) ---
vec3 white_balance_unity(vec3 c, float temp_val, float tint_val) {
	float t1 = temp_val * 10.0 / 6.0 / 100.0;
	float t2 = tint_val * 10.0 / 6.0 / 100.0;
	float x = 0.31271 - t1 * (t1 < 0.0 ? 0.1 : 0.05);
	float standard_y = 2.87 * x - 3.0 * x * x - 0.27509507;
	float y = standard_y + t2 * 0.05;

	vec3 w1 = vec3(0.949237, 1.03542, 1.08728);
	float Y = 1.0;
	float X = Y * x / y;
	float Z = Y * (1.0 - x - y) / y;
	float L = 0.7328 * X + 0.4296 * Y - 0.1624 * Z;
	float M = -0.7036 * X + 1.6975 * Y + 0.0061 * Z;
	float S = 0.0030 * X + 0.0136 * Y + 0.9834 * Z;
	vec3 w2 = vec3(L, M, S);
	vec3 balance = vec3(w1.x / w2.x, w1.y / w2.y, w1.z / w2.z);

	const mat3 LIN_2_LMS = mat3(
		vec3(3.90405e-1, 7.08416e-2, 2.31082e-2),
		vec3(5.49941e-1, 9.63172e-1, 1.28021e-1),
		vec3(8.92632e-3, 1.35775e-3, 9.36245e-1)
	);
	const mat3 LMS_2_LIN = mat3(
		vec3(2.85847e+0, -2.10182e-1, -4.18120e-2),
		vec3(-1.62879e+0, 1.15820e+0, -1.18169e-1),
		vec3(-2.48910e-2, 3.24281e-4, 1.06867e+0)
	);
	vec3 lms = LIN_2_LMS * c;
	lms *= balance;
	return max(LMS_2_LIN * lms, vec3(0.0));
}

// --- Unity PPSv2 Trackball Lift / Gain (ColorUtilities.cs) ---
vec3 prepare_lift(vec4 v) {
	vec3 rgb = v.rgb;
	float lum = dot(rgb, vec3(0.2126729, 0.7151522, 0.0721750));
	rgb = (rgb - lum) * 0.5 + v.w;
	return rgb * 0.25;
}

vec3 prepare_gain(vec4 v) {
	vec3 rgb = v.rgb;
	float lum = dot(rgb, vec3(0.2126729, 0.7151522, 0.0721750));
	rgb = (rgb - lum) * 0.5 + v.w;
	return max(vec3(1.0) + rgb * 0.5, vec3(0.05));
}

// --- Exact Unity PPSv2 Neutral Tonemapper (Tonemapper.Neutral = 1) ---
vec3 neutral_curve(vec3 x, float a, float b, float c, float d, float e, float f) {
	return ((x * (a * x + c * b) + d * e) / (x * (a * x + b) + d * f)) - e / f;
}

vec3 neutral_tonemap(vec3 x) {
	const float a = 0.2;
	const float b = 0.29;
	const float c = 0.24;
	const float d = 0.272;
	const float e = 0.02;
	const float f = 0.3;
	const float white_level = 5.3;
	const float white_clip = 1.0;

	vec3 white_scale = vec3(1.0) / neutral_curve(vec3(white_level), a, b, c, d, e, f);
	x = neutral_curve(x * white_scale, a, b, c, d, e, f);
	x *= white_scale;
	x /= vec3(white_clip);
	return clamp(x, vec3(0.0), vec3(1.0));
}

vec3 srgb_to_linear(vec3 c) {
	return pow(max(c, vec3(0.0)), vec3(2.2));
}

vec3 linear_to_srgb(vec3 c) {
	return pow(max(c, vec3(0.0)), vec3(1.0 / 2.2));
}

void fragment() {
	vec2 uv = UV;

	// 1. ShockWave UV distortion (BeforeStack)
	if (sw_active > 0.5 && sw_speed > 0.0001) {
		vec2 sdir = uv - vec2(sw_focal_x, sw_focal_y);
		float dist = length(sdir);
		float st = fract(sw_time * sw_speed);
		vec2 suv = vec2(smoothstep(st - sw_size, st + sw_size, dist));
		suv *= -suv;
		suv *= normalize(sdir + vec2(1e-5)) * sw_magnification;
		uv = clamp(uv + suv, vec2(0.0), vec2(1.0));
	}

	// 2. DigitalGlitch -> AnalogGlitch -> ChromaticAberration
	vec3 color;
	if (chromatic_aberration > 0.001) {
		// Unity PPSv2 radial spectral Chromatic Aberration (5-tap smooth fringe)
		vec2 coords = 2.0 * uv - 1.0;
		vec2 end = uv - coords * dot(coords, coords) * chromatic_aberration * 0.035;
		vec2 delta = (end - uv) / 4.0;
		vec3 sum = vec3(0.0);
		vec3 filter_sum = vec3(0.0);
		for (int i = 0; i < 5; i++) {
			float t = (float(i) + 0.5) / 5.0;
			vec2 sample_uv = clamp(uv + delta * float(i), vec2(0.0), vec2(1.0));
			vec3 s = sample_glitched(sample_uv);
			// Spectral LUT approximation (Red -> Green -> Blue across radial tap)
			vec3 w = vec3(
				clamp(1.0 - t * 2.0, 0.0, 1.0),
				clamp(1.0 - abs(t - 0.5) * 2.0, 0.0, 1.0),
				clamp(t * 2.0 - 1.0, 0.0, 1.0)
			);
			sum += s * w;
			filter_sum += w;
		}
		color = sum / max(filter_sum, vec3(0.0001));
	} else {
		color = sample_glitched(uv);
	}

	// Convert sRGB viewport texture to linear for exact Unity Linear-space ColorGrading
	color = srgb_to_linear(color);

	// 3. Unity ColorGrading (PostExposure, ColorFilter, WhiteBalance, Lift/Gain, Contrast, Saturation)
	color *= pow(2.0, post_exposure);
	color *= color_filter;
	color = white_balance_unity(color, white_balance, tint);

	// Trackball Lift & Gain
	vec3 lift_v = prepare_lift(cg_lift);
	vec3 gain_v = prepare_gain(cg_gain);
	color = max(color * gain_v + lift_v * (1.0 - clamp(color, 0.0, 1.0)), vec3(0.0));

	// Contrast (around linear mid-grey 0.18)
	float c_fac = contrast * 0.01 + 1.0;
	color = max((color - 0.18) * c_fac + 0.18, vec3(0.0));

	// Saturation
	float s_fac = saturation * 0.01 + 1.0;
	float luma = dot(color, vec3(0.2126729, 0.7151522, 0.0721750));
	color = max(mix(vec3(luma), color, s_fac), vec3(0.0));

	// 4. Unity Neutral Tonemapper + sRGB encode
	color = neutral_tonemap(color);
	color = linear_to_srgb(color);

	// 5. Exact Unity PPSv2 Vignette (intensity 0.2, smoothness 1.0)
	vec2 d = abs(UV - 0.5) * vignette_intensity * 3.0;
	float vfactor = pow(clamp(1.0 - dot(d, d), 0.0, 1.0), vignette_smoothness * 5.0);
	color *= vfactor;

	COLOR = vec4(color, 1.0);
}
