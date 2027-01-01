shader_type spatial;
// Holographic neon-orange energy barrier for the ghost-house traversable wall.
render_mode blend_mix, depth_draw_opaque, cull_disabled, unshaded;

uniform vec4 barrier_color : source_color = vec4(1.0, 0.48, 0.05, 1.0);
uniform vec4 scan_color : source_color = vec4(1.0, 0.85, 0.35, 1.0);

varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float scan = sin(v_world_pos.y * 28.0 - TIME * 6.0) * 0.5 + 0.5;
	float bars = step(0.65, fract(v_world_pos.y * 4.0 - TIME * 0.8));
	float fresnel = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.0);
	float pulse = 0.82 + 0.18 * sin(TIME * 4.0);

	vec3 col = mix(barrier_color.rgb, scan_color.rgb, scan * 0.35 + fresnel * 0.55);
	ALBEDO = col * (1.15 + bars * 0.35) * pulse;
	ALPHA = clamp(0.28 + scan * 0.14 + bars * 0.14 + fresnel * 0.35, 0.18, 0.82);
}
