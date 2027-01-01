shader_type spatial;
// Frosted industrial amber-glass barrier for the ghost house gate (grounded,
// translucent glass with subtle horizontal security bars — not harsh neon).
render_mode blend_mix, depth_draw_opaque, cull_disabled;

uniform vec4 barrier_color : source_color = vec4(0.85, 0.48, 0.15, 1.0);
uniform vec4 bar_color : source_color = vec4(0.98, 0.72, 0.35, 1.0);

varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float bars = smoothstep(0.75, 0.85, sin(v_world_pos.y * 16.0 - TIME * 1.8) * 0.5 + 0.5);
	float fresnel = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.2);

	ALBEDO = mix(barrier_color.rgb, bar_color.rgb, bars * 0.45 + fresnel * 0.35);
	ROUGHNESS = 0.25;
	METALLIC = 0.1;
	EMISSION = barrier_color.rgb * (0.28 + bars * 0.32 + fresnel * 0.25);
	ALPHA = clamp(0.24 + bars * 0.16 + fresnel * 0.28, 0.20, 0.68);
}
