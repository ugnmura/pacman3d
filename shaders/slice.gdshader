shader_type spatial;
// Port of "Custom/Slice" (Slice.shader): a Standard-surface material that
// additionally clips the mesh against the portal plane. A point is drawn only
// if dot(sliceCentre + sliceNormal*sliceOffsetDst - worldPos, sliceNormal) >= 0.
// sliceNormal zero => no clipping (original resets it to zero off-portal).

uniform sampler2D albedo : filter_linear, source_color;
// 1.0 = sample the albedo texture and tint by albedo_color; 0.0 = use
// albedo_color as a solid colour (so a traveller can be a flat-coloured body,
// e.g. the player, without a texture).
uniform float has_albedo : hint_range(0.0, 1.0) = 0.0;
uniform vec4 albedo_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float roughness : hint_range(0.0, 1.0) = 0.5;

uniform vec3 slice_normal = vec3(0.0);
uniform vec3 slice_centre = vec3(0.0);
uniform float slice_offset_dst = 0.0;

varying vec2 v_uv;
varying vec3 v_world_pos;

void vertex() {
	v_uv = UV;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (dot(slice_normal, slice_normal) > 1e-8) {
		vec3 adjusted_centre = slice_centre + slice_normal * slice_offset_dst;
		float d = dot(adjusted_centre - v_world_pos, slice_normal);
		if (d < 0.0) {
			discard;
		}
	}
	if (has_albedo > 0.5) {
		ALBEDO = texture(albedo, v_uv).rgb * albedo_color.rgb;
	} else {
		ALBEDO = albedo_color.rgb;
	}
	METALLIC = metallic;
	ROUGHNESS = roughness;
}
