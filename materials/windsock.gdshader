shader_type spatial;
render_mode cull_disabled;
// Striped sock of a windsock. UV.y runs from its ring to its end.

#include "res://shaders/cel.gdshaderinc"

uniform vec4 color : source_color = vec4(0.95, 0.36, 0.22, 1.0);
uniform vec4 stripe_color : source_color = vec4(1.0, 0.97, 0.92, 1.0);

void fragment() {
	ALBEDO = mix(color.rgb, stripe_color.rgb, step(0.5, fract(UV.y * 2.5)));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
