shader_type spatial;
// Walls of the ice castle: rows of big ice blocks, with frost on what faces up.
// Placed in the world, so that walls line up. Round towers measure around.

#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/ornament.gdshaderinc"

uniform vec4 ice_color : source_color = vec4(0.36, 0.56, 0.86, 1.0);
uniform vec4 light_color : source_color = vec4(0.44, 0.66, 0.93, 1.0);
uniform vec4 deep_color : source_color = vec4(0.29, 0.47, 0.79, 1.0);
uniform vec4 joint_color : source_color = vec4(0.2, 0.33, 0.66, 1.0);
uniform vec4 shine_color : source_color = vec4(0.72, 0.9, 1.0, 1.0);
uniform vec4 snow_color : source_color = vec4(0.93, 0.97, 1.0, 1.0);
uniform float row_height : hint_range(0.3, 6.0) = 1.35;
// Radius of a round wall. 0 = a flat one. CastleTower sets it.
instance uniform float round_radius = 0.0;

varying vec3 place;
varying vec3 local_position;
varying vec3 world_normal;

float random(vec2 p) {
	return fract(sin(dot(floor(p), vec2(12.99, 78.23))) * 437.58);
}

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	local_position = VERTEX;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	float pixel = length(fwidth(place)) * 0.7;
	vec3 color;
	if (world_normal.y > 0.6) {
		color = snow_color.rgb;
	} else {
		float along = abs(world_normal.x) > abs(world_normal.z) ? place.z : place.x;
		float block_length = row_height * 1.9;
		if (round_radius > 0.0) {
			// Whole blocks around it.
			float count = max(round(TAU * round_radius / block_length), 3.0);
			along = (atan(local_position.x, local_position.z) / TAU + 0.5) * count * block_length;
		}
		float row = floor(place.y / row_height);
		float up = fract(place.y / row_height) * row_height;
		float block = along / block_length + mod(row, 2.0) * 0.5;
		if (round_radius > 0.0) {
			block = mod(block, max(round(TAU * round_radius / block_length), 3.0));
		}
		float from_side = fract(block) * block_length;
		float edge = min(min(up, row_height - up), min(from_side, block_length - from_side));
		float pick = random(vec2(block, row));
		color = pick < 0.22 ? deep_color.rgb : (pick > 0.8 ? light_color.rgb : ice_color.rgb);
		// A slanted streak of light on some of them.
		float streak = abs(from_side - block_length * 0.3 - up * 0.5) - 0.07;
		streak = max(streak, 0.3 - edge);
		color = mix(color, shine_color.rgb, fill(streak, pixel) * step(0.72, fract(pick * 7.0)));
		color = mix(color, joint_color.rgb, fill(edge - 0.045, pixel));
	}
	ALBEDO = color;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
