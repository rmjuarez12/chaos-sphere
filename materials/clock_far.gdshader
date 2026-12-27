shader_type spatial;
// Clockwork in the distance: one colour, fading into the haze of the sky.

#include "res://shaders/cel.gdshaderinc"
#include "res://materials/mist.gdshaderinc"

uniform vec4 color : source_color = vec4(1.0);

void fragment() {
	float mist = mist_at(VERTEX);
	ALBEDO = color.rgb * (1.0 - mist);
	EMISSION = mist_color * mist;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
