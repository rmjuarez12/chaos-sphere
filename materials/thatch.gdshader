shader_type spatial;
// Roof of dry leaves: rows of bundles that hang over the ones below.

#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/ornament.gdshaderinc"

uniform vec4 straw_color : source_color = vec4(0.9, 0.74, 0.38, 1.0);
uniform vec4 other_color : source_color = vec4(0.8, 0.62, 0.3, 1.0);
uniform vec4 edge_color : source_color = vec4(0.5, 0.35, 0.18, 1.0);
uniform float row_height : hint_range(0.1, 5.0) = 0.75;
uniform float bundles : hint_range(3.0, 100.0) = 30.0;

varying vec3 local_position;

float random(float n) {
	return fract(sin(n * 12.99) * 437.58);
}

void vertex() {
	local_position = VERTEX;
}

void fragment() {
	float pixel = max(length(fwidth(local_position)) * 0.7, 0.002);
	float around = atan(local_position.x, local_position.z) / 6.28318 * bundles;
	float row = floor(local_position.y / row_height);
	float bundle = floor(around + mod(row, 2.0) * 0.5);
	float across = abs(fract(around + mod(row, 2.0) * 0.5) - 0.5);
	float up = fract(local_position.y / row_height) * row_height;
	vec3 color = mix(straw_color.rgb, other_color.rgb, step(0.5, random(bundle + row * 17.0)));
	// The rounded lower end of each bundle.
	float edge = up - 0.05 - across * across * 0.9;
	color = mix(color, edge_color.rgb, fill(edge, pixel) * (1.0 - smoothstep(0.1, 0.35, pixel)));
	ALBEDO = color;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
