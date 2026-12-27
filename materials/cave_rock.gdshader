shader_type spatial;
// Rock inside a volcano: the same layers as the crater's wall, but placed in the
// world, so that blocks next to each other read as one mass of rock.

#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/ornament.gdshaderinc"

uniform vec4 rock_color : source_color = vec4(0.4, 0.25, 0.33, 1.0);
uniform vec4 layer_color : source_color = vec4(0.32, 0.18, 0.28, 1.0);
uniform vec4 ember_color : source_color = vec4(1.0, 0.45, 0.1, 1.0);
// Metres from one layer to the next.
uniform float layer_height : hint_range(1.0, 20.0) = 3.2;
// Share of the layers with a glowing seam.
uniform float ember_amount : hint_range(0.0, 1.0) = 0.3;

varying vec3 place;

float random(float n) {
	return fract(sin(n * 12.99) * 437.58);
}

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float along = place.x + place.z;
	float wave = place.y + sin(along * 0.35) * 0.7 + sin(along * 0.9 + place.x * 0.4) * 0.3;
	float pixel = length(fwidth(place)) * 0.7;
	float layer = floor(wave / layer_height);
	float inside = abs(fract(wave / layer_height) - 0.5) * layer_height;
	vec3 color = mix(rock_color.rgb, layer_color.rgb, fill(inside - layer_height * 0.25, pixel));
	// Seams come and go along the layer.
	float width = 0.1 * step(random(layer + 5.0), ember_amount) * smoothstep(0.1, 0.6, sin(along * 0.3 + layer * 2.0));
	float seam = fill(inside - width, pixel) * step(0.01, width);
	ALBEDO = mix(color, vec3(0.0), seam);
	EMISSION = ember_color.rgb * seam;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
