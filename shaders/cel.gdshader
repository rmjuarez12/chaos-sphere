shader_type spatial;
// Cel-shaded surface in one colour, for props.

#include "res://shaders/cel.gdshaderinc"

uniform vec4 color : source_color = vec4(1.0);
uniform vec4 glow_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float glow : hint_range(0.0, 4.0) = 0.0;

void fragment() {
	ALBEDO = color.rgb;
	EMISSION = glow_color.rgb * glow;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
