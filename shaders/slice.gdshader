shader_type spatial;
// Sculpted cyber-arcade ghost & traveller shader (port of Slice.shader).
// Supports smooth animated skirt undulation, rich dome-to-hem gradient,
// Fresnel rim glow, frightened warning flash, and exact portal-plane clipping.

uniform sampler2D albedo : filter_nearest, repeat_disable, source_color;
uniform float has_albedo : hint_range(0.0, 1.0) = 0.0;
uniform vec4 albedo_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 hem_color : source_color = vec4(0.55, 0.55, 0.7, 1.0);
uniform float use_hem_gradient : hint_range(0.0, 1.0) = 0.0;
uniform float metallic : hint_range(0.0, 1.0) = 0.05;
uniform float roughness : hint_range(0.0, 1.0) = 0.28;
uniform float emission_strength : hint_range(0.0, 2.0) = 0.28;
uniform float rim_strength : hint_range(0.0, 2.0) = 0.65;
uniform float skirt_wave : hint_range(0.0, 1.0) = 0.0;
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;

uniform vec3 slice_normal = vec3(0.0);
uniform vec3 slice_centre = vec3(0.0);
uniform float slice_offset_dst = 0.0;

varying vec2 v_uv;
varying vec3 v_world_pos;
varying float v_local_y;

void vertex() {
	vec3 v = VERTEX;
	if (skirt_wave > 0.001 && v.y < 0.1) {
		float weight = clamp((0.1 - v.y) / 0.85, 0.0, 1.0);
		float w2 = weight * weight;
		float ang = atan(v.x, v.z);
		float wave_y = sin(ang * 3.0 + TIME * 5.2) * 0.045 * w2 * skirt_wave;
		float wave_r = cos(ang * 6.0 - TIME * 4.5) * 0.028 * w2 * skirt_wave;
		vec2 radial = length(v.xz) > 0.001 ? normalize(v.xz) : vec2(0.0);
		v.y += wave_y;
		v.x += radial.x * wave_r;
		v.z += radial.y * wave_r;
	}
	VERTEX = v;
	v_uv = UV;
	v_local_y = v.y;
	v_world_pos = (MODEL_MATRIX * vec4(v, 1.0)).xyz;
}

void fragment() {
	if (dot(slice_normal, slice_normal) > 1e-8) {
		vec3 adjusted_centre = slice_centre + slice_normal * slice_offset_dst;
		float d = dot(adjusted_centre - v_world_pos, slice_normal);
		if (d < 0.0) {
			discard;
		}
	}
	vec3 col;
	if (has_albedo > 0.5) {
		col = texture(albedo, v_uv).rgb * albedo_color.rgb;
	} else {
		col = albedo_color.rgb;
	}
	if (use_hem_gradient > 0.5) {
		float grad = smoothstep(-0.72, 0.25, v_local_y);
		col = mix(col * hem_color.rgb, col, grad);
	}
	col = mix(col, vec3(1.0, 1.0, 1.0), flash_amount);
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.4);
	ALBEDO = col;
	METALLIC = metallic;
	ROUGHNESS = roughness;
	EMISSION = col * (emission_strength + fresnel * rim_strength + flash_amount * 0.75);
}
