shader_type spatial;
// Skin of the giant serpent: a pale belly with plates, green sides with scales, and
// diamonds along its back. UV.x is how far around it is (0 and 1 = the belly,
// 0.5 = the back), UV.y how far along it in metres.

#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/ornament.gdshaderinc"
#include "res://materials/mist.gdshaderinc"

uniform vec4 skin_color : source_color = vec4(0.13, 0.55, 0.36, 1.0);
uniform vec4 scale_color : source_color = vec4(0.08, 0.42, 0.31, 1.0);
uniform vec4 diamond_color : source_color = vec4(0.95, 0.68, 0.18, 1.0);
uniform vec4 heart_color : source_color = vec4(0.78, 0.2, 0.2, 1.0);
uniform vec4 belly_color : source_color = vec4(0.95, 0.88, 0.62, 1.0);
uniform vec4 plate_color : source_color = vec4(0.78, 0.66, 0.42, 1.0);
/// Metres from one diamond to the next.
uniform float diamond_length = 2.4;
/// Off for the head, which has no such UVs.
uniform bool has_pattern = true;

void fragment() {
	vec3 color = skin_color.rgb;
	if (has_pattern) {
		float pixel = max(fwidth(UV.y), 0.002);
		float from_back = abs(UV.x - 0.5) * 7.0;
		// Scales: rows of rounded tiles, each shifted by half a tile.
		vec2 tile = vec2(UV.x * 18.0, UV.y * 2.6);
		tile.x += 0.5 * step(1.0, mod(tile.y, 2.0));
		vec2 cell = fract(tile) - vec2(0.5, 0.0);
		float edge = abs(length(vec2(cell.x * 1.1, cell.y)) - 0.62) - 0.07;
		color = mix(color, scale_color.rgb, fill(edge, pixel * 2.6) * (1.0 - smoothstep(0.03, 0.12, pixel)));
		float along = abs(fract(UV.y / diamond_length) - 0.5) * diamond_length;
		float diamond = along + from_back * 0.85 - 1.0;
		color = mix(color, scale_color.rgb, fill(diamond - 0.16, pixel));
		color = mix(color, diamond_color.rgb, fill(diamond, pixel));
		color = mix(color, heart_color.rgb, fill(diamond + 0.5, pixel));
		vec3 belly = mix(belly_color.rgb, plate_color.rgb, fill(abs(fract(UV.y * 1.4) - 0.5) / 1.4 - 0.05, pixel));
		color = mix(color, belly, fill(0.3 - abs(UV.x - 0.5), fwidth(from_back) / 7.0 + 0.0001));
	}
	float mist = mist_at(VERTEX);
	ALBEDO = color * (1.0 - mist);
	EMISSION = mist_color * mist;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
