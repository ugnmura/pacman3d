shader_type canvas_item;
// Port of the Unity custom post stack the original applies every frame
// (before-stack): DigitalGlitch + AnalogGlitch, plus the ShockWave effect and
// the ColorGrading (white balance) / ChromaticAberration / Vignette kept on the
// volume profile. The 3D world is rendered into a SubViewport and sampled
// through this material on a full-screen rect.

uniform sampler2D tex : filter_linear_mipmap;

// ShockWave (port of ShockWave.shader)
uniform float sw_focal_x : hint_range(0.0, 1.0) = 0.5;
uniform float sw_focal_y : hint_range(0.0, 1.0) = 0.5;
uniform float sw_size : hint_range(0.0, 1.0) = 0.0;             // size * 0.1
uniform float sw_magnification : hint_range(-1.0, 1.0) = 0.0;  // -mag * 0.1
uniform float sw_speed = 0.0;
uniform float sw_time = 0.0;
uniform float sw_active = 0.0;

// AnalogGlitch (port of AnalogGlitch.shader)
uniform float gl_scanline_jitter = 0.0;     // displacement
uniform float gl_scanline_thresh = 0.0;     // threshold
uniform float gl_vertical_jump_amount = 0.0;
uniform float gl_vertical_jump_time = 0.0;
uniform float gl_horizontal_shake = 0.0;
uniform float gl_color_drift_amount = 0.0;
uniform float gl_color_drift_time = 0.0;
uniform float gl_time = 0.0;

// DigitalGlitch (port of DigitalGlitch.shader; procedural noise stands in for
// the CPU-generated noise/trash textures the original uploads each frame)
uniform float dg_intensity = 0.0;
uniform float dg_time = 0.0;

// ColorGrading white balance (temperature, -100..100). -50 normal / 50 power pellet.
uniform float white_balance = -50.0;

// ChromaticAberration (0..1). 0.2 normal / 1.0 power pellet.
uniform float chromatic_aberration = 0.2;

// Vignette (profile: intensity 0.2, smoothness 1).
uniform float vignette_intensity = 0.2;
uniform float vignette_smoothness = 1.0;

float nrand(float x, float y) {
	return fract(sin(dot(vec2(x, y), vec2(12.9898, 78.233))) * 43758.5453);
}

vec4 glitch_noise(vec2 uv) {
	float t = floor(dg_time * 30.0);
	float h1 = nrand(uv.x * 64.0 + t, uv.y * 32.0 + t * 1.7);
	float h2 = nrand(uv.x * 32.0 - t, uv.y * 64.0 + t * 2.3);
	float h3 = nrand(uv.x * 128.0 + t * 3.1, uv.y * 128.0 - t);
	float h4 = nrand(uv.x * 16.0 + t, uv.y * 16.0 + t * 5.1);
	return vec4(h1, h2, h3, h4);
}

// The digital-glitch stage, applied at an arbitrary uv (so the analog stage
// can sample it at jittered coordinates, exactly like the original where the
// analog pass reads the digital pass's output texture).
vec4 sample_after_digital(vec2 uv) {
	if (dg_intensity <= 0.0001) {
		return texture(tex, uv);
	}
	vec4 glitch = glitch_noise(uv);
	float thresh = 1.001 - dg_intensity * 1.001;
	float w_d = step(thresh, pow(glitch.z, 2.5));
	float w_f = step(thresh, pow(glitch.w, 2.5));
	float w_c = step(thresh, pow(glitch.z, 3.5));

	vec2 uv2 = fract(uv + glitch.xy * w_d);
	vec4 source = texture(tex, uv2);
	vec4 trash = texture(tex, fract(uv2 + vec2(glitch.z, glitch.w) * 0.15));
	vec3 gcol = mix(source.rgb, trash.rgb, w_f);
	vec3 neg = clamp(gcol.gbr + (1.0 - dot(gcol, vec3(1.0))) * 0.5, 0.0, 1.0);
	gcol = mix(gcol, neg, w_c);
	return vec4(gcol, source.a);
}

void fragment() {
	vec2 uv = UV;
	vec4 color4 = sample_after_digital(uv);
	float alpha = 1.0;

	// ---- AnalogGlitch ----
	if (gl_scanline_jitter > 0.0001 || gl_vertical_jump_amount > 0.0001
			|| gl_horizontal_shake > 0.0001 || gl_color_drift_amount > 0.0001) {
		float u = uv.x;
		float v = uv.y;
		float jitter = nrand(v, gl_time) * 2.0 - 1.0;
		jitter *= step(gl_scanline_thresh, abs(jitter)) * gl_scanline_jitter;
		float jump = mix(v, fract(v + gl_vertical_jump_time), gl_vertical_jump_amount);
		float shake = (nrand(gl_time, 2.0) - 0.5) * gl_horizontal_shake;
		float drift = sin(jump + gl_color_drift_time) * gl_color_drift_amount;
		vec4 src1 = sample_after_digital(fract(vec2(u + jitter + shake, jump)));
		vec4 src2 = sample_after_digital(fract(vec2(u + jitter + shake + drift, jump)));
		color4 = vec4(src1.r, src2.g, src1.b, 1.0);
	}

	vec3 color = color4.rgb;

	// ---- ChromaticAberration ----
	if (chromatic_aberration > 0.0001) {
		vec2 dir = uv - 0.5;
		float amt = chromatic_aberration * 0.01;
		float r = texture(tex, uv + dir * amt).r;
		float bb = texture(tex, uv - dir * amt).b;
		color = vec3(r, color.g, bb);
	}

	// ---- White balance (temperature) + Unity ColorGrading punch ----
	// Profile: saturation +25, contrast +50, cool lift / warm gain, temp -50/+50.
	if (abs(white_balance) > 0.0001) {
		float t = clamp(white_balance / 100.0, -1.0, 1.0) * 0.18;
		color.r *= 1.0 + t;
		color.b *= 1.0 - t;
	}
	float luma = dot(color, vec3(0.2126, 0.7152, 0.0722));
	color = mix(vec3(luma), color, 1.2);
	color = clamp((color - 0.5) * 1.18 + 0.5, 0.0, 1.0);

	// ---- ShockWave (port of ShockWave.shader) ----
	if (sw_active > 0.5 && sw_speed > 0.0001) {
		vec2 sdir = uv - vec2(sw_focal_x, sw_focal_y);
		float dist = length(sdir);
		float st = fract(sw_time * sw_speed);
		vec2 suv = vec2(smoothstep(st - sw_size, st + sw_size, dist));
		suv *= -suv;
		suv *= normalize(sdir + vec2(1e-5)) * sw_magnification;
		suv += uv;
		color = texture(tex, clamp(suv, vec2(0.0), vec2(1.0))).rgb;
	}

	// ---- Vignette ----
	vec2 vc = uv - 0.5;
	float vd = length(vc) * sqrt(2.0);
	float vig = 1.0 - vignette_intensity * smoothstep(1.0 - vignette_smoothness, 1.0, vd);
	color *= vig;

	COLOR = vec4(color, alpha);
}
