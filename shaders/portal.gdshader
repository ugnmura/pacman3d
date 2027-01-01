shader_type spatial;
// Port of "Custom/Portal" (Portal.shader). The portal screen samples the linked
// portal's view texture using screen-space UVs so the portal acts as a seamless
// see-through window into the destination; display_mask=1 shows the view, 0
// shows the inactive colour.
render_mode unshaded, cull_disabled;

uniform sampler2D view_tex : filter_linear, source_color;
uniform vec4 inactive_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform int display_mask = 1;

void fragment() {
	vec4 portal_col = texture(view_tex, SCREEN_UV);
	ALBEDO = portal_col.rgb * float(display_mask) + inactive_color.rgb * float(1 - display_mask);
}
