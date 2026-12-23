shader_type spatial;
// Speed line for particles that stretch along their flight (transform align
// "Y to Velocity"): pointed at the back, with a bright core and an ink line.
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;

#include "res://shaders/particle_billboard.gdshaderinc"

uniform vec4 core_color : source_color = vec4(1.0);
// Share of the streak's width.
uniform float core_width : hint_range(0.0, 1.0) = 0.3;

void vertex() {
	POSITION = pull_forward(PROJECTION_MATRIX, MODELVIEW_MATRIX * vec4(VERTEX, 1.0), 0.5);
}

void fragment() {
	float across = abs(UV.x - 0.5) * 2.0;
	// 0 at the tip, 1 at the tail.
	float along = UV.y;
	float half_width = min(sqrt(along * 8.0), 1.0) * (1.0 - along) * 1.1;
	half_width = min(half_width, 0.95);
	float d = across - half_width;
	// Thinner toward the tail, or that would be nothing but ink.
	float ink = ink_width * half_width;
	vec3 fill = mix(COLOR.rgb, core_color.rgb, inside(d + ink + (1.0 - core_width) * 0.5));
	ALBEDO = mix(ink_color.rgb, fill, inside(d + ink));
	ALPHA = inside(d) * COLOR.a;
}
