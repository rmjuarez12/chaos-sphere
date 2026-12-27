shader_type spatial;
// Wall of a clock tower: rows of stone blocks with tall windows, some of them lit.

#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/ornament.gdshaderinc"

uniform vec4 stone_color : source_color = vec4(0.9, 0.9, 0.95, 1.0);
uniform vec4 joint_color : source_color = vec4(0.68, 0.72, 0.86, 1.0);
uniform vec4 frame_color : source_color = vec4(0.93, 0.76, 0.42, 1.0);
uniform vec4 window_color : source_color = vec4(0.25, 0.32, 0.55, 1.0);
uniform vec4 lit_color : source_color = vec4(1.0, 0.84, 0.48, 1.0);
uniform float row_height : hint_range(0.2, 5.0) = 1.0;
// Size of the piece of wall that gets one window. 0 = no windows.
uniform float window_spacing : hint_range(0.0, 20.0) = 4.0;
// Half the size of the box; StagePiece sets it.
instance uniform vec3 half_size = vec3(1.0);
instance uniform float windows : hint_range(0.0, 1.0) = 1.0;

varying vec3 place;
varying vec3 facing_out;

void vertex() {
	place = VERTEX;
	facing_out = NORMAL;
}

float random(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec3 color = stone_color.rgb;
	vec3 light_color = vec3(0.0);
	if (abs(facing_out.y) < 0.5) {
		bool is_side = abs(facing_out.x) > 0.5;
		vec2 p = vec2(is_side ? place.z : place.x, place.y + half_size.y);
		float half_width = is_side ? half_size.z : half_size.x;
		float pixel = length(fwidth(place)) * 0.7;
		float detail = 1.0 - smoothstep(0.06, 0.3, pixel);
		float row = floor(p.y / row_height);
		float along = p.x / (row_height * 1.8) + mod(row, 2.0) * 0.5;
		vec2 block = abs(vec2(fract(along) - 0.5, fract(p.y / row_height) - 0.5));
		float joint = min((0.5 - block.x) * row_height * 1.8, (0.5 - block.y) * row_height) - 0.045;
		if (random(vec2(floor(along), row)) < 0.2) {
			color = mix(color, joint_color.rgb, 0.4 * detail);
		}
		color = mix(color, joint_color.rgb, fill(joint, pixel) * detail);
		if (window_spacing > 0.0 && windows > 0.5) {
			// They always fit the wall.
			float wide = half_width * 2.0 / max(round(half_width * 2.0 / window_spacing), 1.0);
			float tall = half_size.y * 2.0 / max(round(half_size.y * 2.0 / (window_spacing * 1.5)), 1.0);
			vec2 cell = vec2(floor((p.x + half_width) / wide), floor(p.y / tall));
			vec2 q = vec2((fract((p.x + half_width) / wide) - 0.5) * wide, (fract(p.y / tall) - 0.55) * tall);
			float window = pointed_arch(q, window_spacing * 0.16, window_spacing * 0.4);
			color = mix(color, frame_color.rgb, fill(window - 0.16, pixel));
			bool is_lit = random(cell + round(facing_out.xz) * 3.0) < 0.4;
			vec3 glass = is_lit ? lit_color.rgb : window_color.rgb;
			float bars = min(abs(q.x), abs(fract(q.y / 0.8) - 0.5) * 0.8) - 0.04;
			float inside = fill(window, pixel);
			color = mix(color, mix(glass, frame_color.rgb, fill(bars, pixel) * detail), inside);
			light_color = is_lit ? lit_color.rgb * inside * 0.35 : vec3(0.0);
		}
	}
	ALBEDO = color;
	EMISSION = light_color;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
