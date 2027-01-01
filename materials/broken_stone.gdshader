shader_type spatial;
// Where a stone floor has broken: a pale, chipped edge, rough layers of rock below it,
// and still hot further down. VERTEX.y = 0 is the top of the floor.

#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/ornament.gdshaderinc"
#include "res://shaders/ice_cracks.gdshaderinc"

uniform vec4 chip_color : source_color = vec4(0.86, 0.68, 0.6, 1.0);
uniform vec4 stone_color : source_color = vec4(0.47, 0.27, 0.3, 1.0);
uniform vec4 shade_color : source_color = vec4(0.34, 0.18, 0.23, 1.0);
uniform vec4 crack_color : source_color = vec4(0.16, 0.07, 0.11, 1.0);
uniform vec4 glow_color : source_color = vec4(1.0, 0.5, 0.1, 1.0);
// How thick the tiles on top are, and how far down it starts to glow (metres).
uniform float tile_depth = 0.2;
uniform float hot_depth = 1.7;

varying vec3 local_position;

void vertex() {
	local_position = VERTEX;
}

void fragment() {
	float along = local_position.x + local_position.z * 1.3;
	float across = local_position.z - local_position.x * 0.7;
	float down = -local_position.y;
	vec2 p = vec2(along * 0.9 + across * 0.35, down * 1.15) + 20.0;
	float pixel = length(fwidth(p)) * 0.7;
	vec2 piece = pieces(p);
	vec3 color = mix(stone_color.rgb, shade_color.rgb, step(0.5, piece.y));
	float crack = fill(piece.x - 0.035, pixel);
	color = mix(color, crack_color.rgb, crack);
	float wave = 0.05 * sin(along * 7.0) + 0.04 * sin(across * 11.0);
	color = mix(color, crack_color.rgb, step(down, tile_depth + 0.07 + wave));
	color = mix(color, chip_color.rgb, step(down, tile_depth + wave));
	float heat = step(hot_depth + 0.25 * sin(along * 2.3) + 0.15 * sin(across * 4.1), down) * crack;
	ALBEDO = mix(color, vec3(0.0), heat);
	EMISSION = glow_color.rgb * heat;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
