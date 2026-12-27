shader_type spatial;
// Walls of a ruined temple: rows of big carved blocks, with moss on top that
// hangs down over the edge. Placed in the world, so that walls line up.

#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/ornament.gdshaderinc"
#include "res://materials/mist.gdshaderinc"

uniform vec4 rock_color : source_color = vec4(0.7, 0.68, 0.52, 1.0);
uniform vec4 layer_color : source_color = vec4(0.61, 0.6, 0.47, 1.0);
uniform vec4 crack_color : source_color = vec4(0.36, 0.4, 0.34, 1.0);
uniform vec4 moss_color : source_color = vec4(0.4, 0.68, 0.28, 1.0);
uniform vec4 moss_shade : source_color = vec4(0.27, 0.53, 0.26, 1.0);
uniform float layer_height : hint_range(0.5, 20.0) = 1.6;
// Half the size of a block; StagePiece sets it. Other shapes have no edge on top.
instance uniform vec3 half_size = vec3(1000.0);

varying vec3 place;
varying vec3 local_position;
varying vec3 world_normal;

float random(float n) {
	return fract(sin(n * 12.99) * 437.58);
}

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	local_position = VERTEX;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	float pixel = length(fwidth(place)) * 0.7;
	float along = abs(world_normal.x) > abs(world_normal.z) ? place.z : place.x;
	vec3 color;
	if (world_normal.y > 0.6) {
		float spots = sin(place.x * 1.7 + sin(place.z * 1.1)) * sin(place.z * 1.5 + place.x * 0.6);
		color = mix(moss_color.rgb, moss_shade.rgb, fill(0.55 - spots, pixel * 2.0));
	} else {
		float layer = floor(place.y / layer_height);
		float up = fract(place.y / layer_height) * layer_height;
		float row_edge = min(up, layer_height - up);
		// Every other row is shifted by half a block.
		float block_length = layer_height * 1.9;
		float block = along / block_length + mod(layer, 2.0) * 0.5;
		float side_edge = (0.5 - abs(fract(block) - 0.5)) * block_length;
		color = mix(layer_color.rgb, rock_color.rgb, step(0.4, random(layer * 7.0 + floor(block))));
		// A row with a carved zigzag now and then.
		if (mod(layer, 5.0) == 2.0) {
			float zigzag = abs(fract(along / 1.6) - 0.5) * 1.6;
			color = mix(color, crack_color.rgb, fill(abs(up - 0.4 - zigzag) - 0.07, pixel));
		} else {
			color = mix(color, crack_color.rgb, fill(side_edge - 0.05, pixel));
		}
		color = mix(color, crack_color.rgb, fill(row_edge - 0.05, pixel));
		float down = half_size.y - local_position.y;
		float hang = 0.5 + 0.45 * sin(along * 1.9) * sin(along * 0.7 + 1.0) + 0.35 * abs(sin(along * 3.1));
		color = mix(color, moss_shade.rgb, fill(down - hang - 0.16, pixel));
		color = mix(color, moss_color.rgb, fill(down - hang, pixel));
	}
	float mist = mist_at(VERTEX);
	ALBEDO = color * (1.0 - mist);
	EMISSION = mist_color * mist;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
