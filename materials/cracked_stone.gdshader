shader_type spatial;
// Stone slab that is about to give way: broken into shards by dark cracks,
// with a chipped edge.

#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/ornament.gdshaderinc"

uniform vec4 stone_color : source_color = vec4(0.87, 0.78, 0.62, 1.0);
uniform vec4 shade_color : source_color = vec4(0.73, 0.58, 0.44, 1.0);
uniform vec4 crack_color : source_color = vec4(0.3, 0.19, 0.18, 1.0);
uniform float shards_per_metre : hint_range(0.5, 6.0) = 1.5;
instance uniform vec3 half_size = vec3(1000.0);

varying vec3 local_position;
varying vec3 local_normal;

void vertex() {
	local_position = VERTEX;
	local_normal = NORMAL;
}

vec2 hash2(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}

// x: distance to the nearest crack, y: a random number per shard.
vec2 shards(vec2 p) {
	vec2 cell = floor(p);
	vec2 nearest = vec2(0.0);
	vec2 nearest_cell = vec2(0.0);
	float best = 100.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = cell + vec2(float(x), float(y));
			vec2 to_point = c + 0.1 + 0.8 * hash2(c) - p;
			if (dot(to_point, to_point) < best) {
				best = dot(to_point, to_point);
				nearest = to_point;
				nearest_cell = c;
			}
		}
	}
	float crack = 100.0;
	for (int y = -2; y <= 2; y++) {
		for (int x = -2; x <= 2; x++) {
			vec2 c = nearest_cell + vec2(float(x), float(y));
			vec2 to_point = c + 0.1 + 0.8 * hash2(c) - p;
			if (distance(to_point, nearest) > 0.001) {
				crack = min(crack, dot(0.5 * (nearest + to_point), normalize(to_point - nearest)));
			}
		}
	}
	return vec2(crack, hash2(nearest_cell + 7.0).x);
}

void fragment() {
	vec3 color = shade_color.rgb * 0.8;
	if (local_normal.y > 0.5) {
		vec2 p = local_position.xz * shards_per_metre + 40.0;
		float pixel = length(fwidth(p)) * 0.7;
		vec2 shard = shards(p);
		color = mix(stone_color.rgb, shade_color.rgb, step(0.55, shard.y));
		color = mix(color, crack_color.rgb, fill(shard.x - 0.035, pixel));
		vec2 to_border = half_size.xz - abs(local_position.xz);
		float chips = 0.05 + 0.1 * shard.y;
		color = mix(color, crack_color.rgb, fill(min(to_border.x, to_border.y) - chips, pixel / shards_per_metre));
	}
	ALBEDO = color;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
