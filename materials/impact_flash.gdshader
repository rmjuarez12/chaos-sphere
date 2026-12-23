shader_type spatial;
// Comic "pow": a jagged flash with a white-hot middle and an ink line.
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;

#include "res://shaders/particle_billboard.gdshaderinc"

uniform vec4 middle_color : source_color = vec4(1.0, 1.0, 0.92, 1.0);
uniform float spikes : hint_range(4.0, 20.0, 1.0) = 9.0;
// How deep the gaps between the spikes go.
uniform float spike_depth : hint_range(0.0, 0.8) = 0.5;

void vertex() {
	MODELVIEW_MATRIX = get_billboard(MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, INSTANCE_CUSTOM.x);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float turn = (atan(p.y, p.x) / TAU + 0.5) * spikes;
	// Every other spike is shorter, so it looks drawn by hand.
	float longest = 0.96 - 0.16 * mod(floor(turn), 2.0);
	// 0 at a spike's tip, 1 in the gap; the power bends its sides inward.
	float off_tip = pow(abs(fract(turn) - 0.5) * 2.0, 0.55);
	float edge = longest - spike_depth * off_tip;
	// Along the slanted sides the distance is shorter than along the radius.
	float d = (length(p) - edge) * 0.6;
	vec3 fill = mix(COLOR.rgb, middle_color.rgb, inside(d + 0.16));
	ALBEDO = mix(ink_color.rgb, fill, inside(d + ink_width));
	ALPHA = inside(d) * COLOR.a;
}
