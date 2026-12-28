shader_type spatial;
render_mode cull_disabled;
// Side of a wooden ship: planks, a red band below the deck, and frost that has
// crept up from the ice. UV is in metres: along the ship, and below the deck.
// UV2.x is 1 where the ship is broken off: there you look into its dark inside.

#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/ornament.gdshaderinc"

uniform vec4 wood_color : source_color = vec4(0.52, 0.34, 0.27, 1.0);
uniform vec4 shade_color : source_color = vec4(0.43, 0.27, 0.23, 1.0);
uniform vec4 gap_color : source_color = vec4(0.27, 0.17, 0.18, 1.0);
uniform vec4 band_color : source_color = vec4(0.82, 0.24, 0.26, 1.0);
uniform vec4 inside_color : source_color = vec4(0.17, 0.12, 0.18, 1.0);
uniform vec4 frost_color : source_color = vec4(0.86, 0.95, 1.0, 1.0);
uniform float plank_height = 0.8;
/// How high the frost reaches, in the world.
uniform float frost_height = -3.4;

varying vec3 place;

float zigzag(float x) {
	return abs(fract(x) - 0.5) * 2.0;
}

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float pixel = length(fwidth(UV)) * 0.7;
	vec3 color;
	if (UV2.x > 0.5) {
		// Decks and ribs; UV2.y runs from 0 in the middle to 1 at the outside.
		float line = min(abs(fract(UV.y / 3.2 + 0.5) - 0.5) * 3.2 - 0.17, (0.93 - UV2.y) * 6.0);
		line = min(line, abs(abs(UV.x) - 2.4) - 0.12);
		color = mix(inside_color.rgb, shade_color.rgb, fill(line, pixel));
	} else {
		float inside = fract(UV.y / plank_height) * plank_height;
		float row = floor(UV.y / plank_height);
		color = mix(wood_color.rgb, shade_color.rgb, fill(inside - plank_height * 0.3, pixel));
		float gap = min(inside, plank_height - inside) - 0.045;
		float end = abs(fract(UV.x / 5.5 + row * 0.37) - 0.5) * 5.5 - 0.04;
		color = mix(color, gap_color.rgb, fill(min(gap, end), pixel));
		color = mix(color, band_color.rgb, fill(abs(UV.y - plank_height * 2.5) - plank_height * 0.5, pixel));
	}
	float along = place.x + place.z * 0.7;
	float reach = frost_height + zigzag(along * 0.21) * 1.7 + zigzag(along * 0.53 + 0.3) * 0.9;
	color = mix(color, frost_color.rgb, fill(place.y - reach, length(fwidth(place)) * 0.7));
	ALBEDO = color;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
