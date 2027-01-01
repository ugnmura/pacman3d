shader_type spatial;
// GPU-animated spin & gentle hover for all ~241 faceted pellets rendered in a
// single MultiMeshInstance3D draw call (zero per-pellet CPU overhead).

uniform vec4 albedo_color : source_color = vec4(1.0, 0.78, 0.46, 1.0);
uniform vec4 emission_color : source_color = vec4(1.0, 0.72, 0.32, 1.0);
uniform float emission_energy = 0.42;
uniform float roughness_val = 0.35;
uniform float spin_speed = 1.45;
uniform float bob_amp = 0.055;
uniform float bob_speed = 2.6;

void vertex() {
	vec3 inst_pos = MODEL_MATRIX[3].xyz;
	float phase = inst_pos.x * 0.37 + inst_pos.z * 0.29;
	float ang = TIME * spin_speed + phase;
	float ca = cos(ang);
	float sa = sin(ang);
	// Shrink pellets right in front of the camera so they never block the view.
	vec3 v = VERTEX * mix(0.5, 1.0, smoothstep(0.8, 3.5, distance(inst_pos.xz, CAMERA_POSITION_WORLD.xz)));
	VERTEX = vec3(v.x * ca - v.z * sa, v.y + sin(TIME * bob_speed + phase) * bob_amp / 0.15, v.x * sa + v.z * ca);
	vec3 n = NORMAL;
	NORMAL = vec3(n.x * ca - n.z * sa, n.y, n.x * sa + n.z * ca);
}

void fragment() {
	ALBEDO = albedo_color.rgb;
	ROUGHNESS = roughness_val;
	EMISSION = emission_color.rgb * emission_energy;
}
