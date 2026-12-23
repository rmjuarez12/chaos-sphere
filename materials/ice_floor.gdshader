shader_type spatial;
// Slick ice: clear blue with hard streaks of light, thin cracks, and a rim of
// snow along the edges. No tiles, so it's never mistaken for stone. The streaks
// and cracks stay in place, which makes rolling speed easy to read.

#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/ornament.gdshaderinc"

uniform vec4 ice_color : source_color = vec4(0.36, 0.78, 0.95, 1.0);
uniform vec4 deep_color : source_color = vec4(0.2, 0.6, 0.88, 1.0);
uniform vec4 streak_color : source_color = vec4(0.72, 0.95, 1.0, 1.0);
uniform vec4 snow_color : source_color = vec4(0.97, 0.99, 1.0, 1.0);
uniform vec4 side_color : source_color = vec4(0.18, 0.5, 0.8, 1.0);
// Size of the pieces between the cracks.
uniform float crack_size : hint_range(1.0, 12.0) = 4.5;
uniform float snow_width : hint_range(0.0, 1.0) = 0.24;
// Half the size of the box; StagePiece sets it.
instance uniform vec3 half_size = vec3(1000.0);

varying vec3 local_position;
varying vec3 local_normal;
varying vec3 world_position;

void vertex() {
	local_position = VERTEX;
	local_normal = NORMAL;
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Two random numbers for a cell. In whole numbers: with fract(sin()), rounding
// differs from pixel to pixel and the cracks get speckled.
vec2 hash2(vec2 cell) {
	uvec2 n = uvec2(ivec2(round(cell)) + 32768);
	n = n * 1664525u + 1013904223u;
	n.x += n.y * 1664525u;
	n.y += n.x * 1664525u;
	n ^= n >> uvec2(16u);
	n.x += n.y * 1664525u;
	n.y += n.x * 1664525u;
	n ^= n >> uvec2(16u);
	return vec2(n & uvec2(65535u)) / 65536.0;
}

// x: distance to the nearest crack. y: a random number for the piece.
vec2 pieces(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	vec2 nearest = vec2(0.0);
	vec2 nearest_cell = vec2(0.0);
	float best = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 at = vec2(float(x), float(y));
			vec2 to = at + hash2(cell + at) - f;
			float away = dot(to, to);
			if (away < best) {
				best = away;
				nearest = to;
				nearest_cell = at;
			}
		}
	}
	float edge = 8.0;
	for (int y = -2; y <= 2; y++) {
		for (int x = -2; x <= 2; x++) {
			vec2 at = nearest_cell + vec2(float(x), float(y));
			vec2 to = at + hash2(cell + at) - f;
			vec2 between = to - nearest;
			if (dot(between, between) > 0.0001) {
				edge = min(edge, dot(0.5 * (nearest + to), normalize(between)));
			}
		}
	}
	return vec2(edge, hash2(cell + nearest_cell + 5.0).x);
}

vec3 draw_top() {
	vec2 p = world_position.xz;
	float pixel = length(fwidth(p)) * 0.7;
	float detail = 1.0 - smoothstep(0.1, 0.45, pixel);
	vec2 piece = pieces(p / crack_size);
	vec3 color = mix(ice_color.rgb, deep_color.rgb, step(0.55, piece.y) * 0.45);

	// Pairs of slanted streaks, broken up along their length.
	float across = (p.x + p.y) * 0.7071;
	float along = (p.x - p.y) * 0.7071;
	float lane = floor(across / 3.2);
	float shift = hash2(vec2(lane, 3.0)).x * 7.0;
	float in_lane = across - (lane + 0.5) * 3.2;
	float from_middle = abs(fract((along + shift) / 6.5) - 0.5) * 6.5;
	float wide = max(abs(in_lane) - 0.26, from_middle - 1.7);
	float thin = max(abs(in_lane - 0.6) - 0.07, from_middle - 1.2);
	color = mix(color, streak_color.rgb, fill(min(wide, thin), pixel));

	color = mix(color, snow_color.rgb, fill(piece.x * crack_size - 0.035, pixel) * detail * 0.85);

	vec2 to_border = half_size.xz - abs(local_position.xz);
	float border = min(to_border.x, to_border.y);
	float around = to_border.x < to_border.y ? local_position.z : local_position.x;
	float drift = snow_width * (1.0 + 0.35 * sin(around * 2.6) + 0.2 * sin(around * 6.1 + 1.0));
	color = mix(color, deep_color.rgb, fill(border - drift - 0.06, pixel));
	return mix(color, snow_color.rgb, fill(border - drift, pixel));
}

vec3 draw_side() {
	float along = abs(local_normal.x) > 0.5 ? local_position.z : local_position.x;
	float down = half_size.y - local_position.y;
	float pixel = length(fwidth(vec2(along, down))) * 0.7;
	vec3 color = side_color.rgb;
	// Lighter facets, then snow hanging over the edge.
	float facet = abs(fract((along + down * 0.6) / 1.7) - 0.5) - 0.13;
	color = mix(color, ice_color.rgb, fill(facet * 1.7, pixel) * 0.45);
	float snow = 0.17 + 0.07 * sin(along * 3.1) + 0.04 * sin(along * 7.3 + 2.0);
	return mix(color, snow_color.rgb, fill(down - snow, pixel));
}

void fragment() {
	if (local_normal.y > 0.5) {
		ALBEDO = draw_top();
	} else if (local_normal.y > -0.5) {
		ALBEDO = draw_side();
	} else {
		ALBEDO = side_color.rgb * 0.62;
	}
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
