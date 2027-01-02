shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;
// A bolt of lightning drawn as a band (see LightningTrail): a white core, a bright rim and
// an ink line. UV: x = across (0 to 1). COLOR.a: how much is left of it; it gets thinner.

#include "res://shaders/particle_billboard.gdshaderinc"

uniform vec3 core_color : source_color = vec3(1.0, 1.0, 0.92);
uniform vec3 rim_color : source_color = vec3(1.0, 0.8, 0.1);
uniform float core_width : hint_range(0.0, 1.0) = 0.42;

void vertex() {
	POSITION = pull_forward(PROJECTION_MATRIX, MODELVIEW_MATRIX * vec4(VERTEX, 1.0), 0.6);
}

void fragment() {
	float d = abs(UV.x - 0.5) * 2.0 - 0.95 * COLOR.a;
	vec3 fill = mix(rim_color, core_color, inside(d + 0.95 - core_width));
	ALBEDO = mix(ink_color.rgb, fill, inside(d + ink_width * 2.0));
	ALPHA = inside(d);
}
