shader_type spatial;
// Cyber-arcade neon maze wall & floor shader.
// Preserves the deep midnight walls that make electric-blue EdgeDetect pop,
// while adding crisp tile-aligned cyber-grid lines on floors, subtle crown/base
// trim lighting on walls, and subtle metallic panel seams for depth & speed feel.

uniform vec4 wall_color : source_color = vec4(0.18, 0.20, 0.26, 1.0);
uniform vec4 floor_color : source_color = vec4(0.10, 0.12, 0.18, 1.0);
uniform vec4 grid_color : source_color = vec4(0.12, 0.45, 1.0, 1.0);
uniform vec4 trim_color : source_color = vec4(0.18, 0.55, 1.0, 1.0);
uniform vec4 power_trim_color : source_color = vec4(1.0, 0.42, 0.12, 1.0);
uniform float power_mode : hint_range(0.0, 1.0) = 0.0;
uniform float tile_size = 2.0;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float grid_line(vec2 coord, float width) {
	vec2 f = abs(fract(coord - 0.5) - 0.5) / max(fwidth(coord), vec2(0.0005));
	float line = min(f.x, f.y);
	return 1.0 - clamp(line / width, 0.0, 1.0);
}

void fragment() {
	vec3 accent = mix(trim_color.rgb, power_trim_color.rgb, power_mode);
	float pulse = 0.85 + 0.15 * sin(TIME * (2.0 + power_mode * 5.0));

	if (v_world_normal.y > 0.7 && v_world_pos.y < 0.15) {
		// Floor: deep slate with crisp tile grid + faint sub-grid
		vec2 tile_uv = v_world_pos.xz / tile_size;
		float major = grid_line(tile_uv, 1.4);
		float minor = grid_line(tile_uv * 2.0, 0.85) * 0.28;
		float g = clamp(major + minor, 0.0, 1.0);

		ALBEDO = floor_color.rgb;
		ROUGHNESS = mix(0.45, 0.22, g);
		METALLIC = 0.15;
		EMISSION = mix(grid_color.rgb, power_trim_color.rgb, power_mode * 0.6) * g * 0.55 * pulse;
	} else if (v_world_normal.y > 0.7) {
		// Wall tops (above eye level, seen from above/minimap or looking up)
		ALBEDO = wall_color.rgb * 0.7;
		ROUGHNESS = 0.6;
		METALLIC = 0.1;
		EMISSION = vec3(0.0);
	} else {
		// Vertical corridor walls: subtle panel seams + glowing base/crown accent rails
		float h = clamp(v_world_pos.y / tile_size, 0.0, 1.0);
		float horiz_coord = (abs(v_world_normal.x) > 0.5) ? v_world_pos.z : v_world_pos.x;
		float seam_f = abs(fract(horiz_coord / tile_size - 0.5) - 0.5) / max(fwidth(horiz_coord / tile_size), 0.001);
		float seam = 1.0 - clamp(seam_f / 1.1, 0.0, 1.0);

		// Baseboard & crown neon strips
		float base_rail = smoothstep(0.075, 0.03, abs(h - 0.055));
		float crown_rail = smoothstep(0.065, 0.02, abs(h - 0.94));
		float mid_band = smoothstep(0.035, 0.01, abs(h - 0.5)) * 0.22;

		// Subtle vertical gradient (darker near floor, slightly richer mid-wall)
		vec3 base = wall_color.rgb * mix(0.75, 1.12, sin(h * 3.14159));
		ALBEDO = base;
		ROUGHNESS = mix(0.66, 0.42, seam * 0.5);
		METALLIC = 0.08;
		EMISSION = accent * (base_rail * 0.7 + crown_rail * 0.5 + mid_band + seam * 0.16) * pulse;
	}
}
