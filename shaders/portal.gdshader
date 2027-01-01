shader_type spatial;
// Port of "Custom/Portal" (Portal.shader) enhanced with a subtle animated
// neon-cyan/violet energy rim around the doorway frame while keeping the
// interior 100% crystal-clear see-through via SCREEN_UV.
render_mode unshaded, cull_disabled;

uniform sampler2D view_tex : filter_linear, source_color;
uniform vec4 inactive_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 rim_color_a : source_color = vec4(0.15, 0.85, 1.0, 1.0);
uniform vec4 rim_color_b : source_color = vec4(0.55, 0.25, 1.0, 1.0);
uniform int display_mask = 1;

void fragment() {
	vec4 portal_col = texture(view_tex, SCREEN_UV);
	vec3 base_col = portal_col.rgb * float(display_mask) + inactive_color.rgb * float(1 - display_mask);

	// Subtle symmetrical animated neon energy border along the doorway frame
	vec2 edge = min(UV, 1.0 - UV);
	float border_dist = min(edge.x, edge.y);
	float rim = smoothstep(0.032, 0.0, border_dist);
	float wave = sin(UV.y * 18.0 + TIME * 5.0) * 0.5 + 0.5;
	vec3 rim_col = mix(rim_color_a.rgb, rim_color_b.rgb, wave);

	ALBEDO = mix(base_col, rim_col * 1.35, rim * 0.8);
}
