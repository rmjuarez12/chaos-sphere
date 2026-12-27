shader_type spatial;
render_mode cull_disabled;
// Leaves of a fern: two greens, lighter toward the tips.

#include "res://shaders/cel.gdshaderinc"

uniform vec4 leaf_color : source_color = vec4(0.25, 0.6, 0.29, 1.0);
uniform vec4 tip_color : source_color = vec4(0.5, 0.82, 0.32, 1.0);

varying float out_of;

void vertex() {
	out_of = length(VERTEX.xz);
}

void fragment() {
	ALBEDO = mix(leaf_color.rgb, tip_color.rgb, step(0.75, out_of));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
