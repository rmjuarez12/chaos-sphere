shader_type spatial;
// Window or door of a cabin, painted on one flat board: panes or panels in a
// frame. With real frames and bars, the ink outline would draw dashes along
// their thin edges, which flicker while the camera moves.

#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/ornament.gdshaderinc"

uniform vec4 frame_color : source_color = vec4(0.36, 0.24, 0.24, 1.0);
uniform vec4 inner_color : source_color = vec4(1.0, 0.84, 0.45, 1.0);
uniform vec4 glow_color : source_color = vec4(1.0, 0.75, 0.32, 1.0);
uniform float glow : hint_range(0.0, 4.0) = 0.8;
uniform float frame_width = 0.14;
/// Half the width of the bars between the panes. 0 = none.
uniform float bar_width = 0.045;
/// Metres between the lines of a door's boards. 0 = none.
uniform float board_width = 0.0;
/// Whether the frame also runs along the bottom.
uniform float has_sill : hint_range(0.0, 1.0) = 1.0;
// Half the size of the box; StagePiece sets it.
instance uniform vec3 half_size = vec3(0.5);

varying vec3 local_position;

void vertex() {
	local_position = VERTEX;
}

void fragment() {
	vec2 p = local_position.xy;
	float pixel = length(fwidth(p)) * 0.7;
	float below = mix(1000.0, half_size.y + p.y, has_sill);
	float border = min(half_size.x - abs(p.x), min(half_size.y - p.y, below)) - frame_width;
	if (bar_width > 0.0) {
		border = min(border, min(abs(p.x), abs(p.y - half_size.y * 0.1)) - bar_width);
	}
	float frame = fill(border, pixel);
	vec3 color = inner_color.rgb;
	if (board_width > 0.0) {
		float line = abs(fract(p.x / board_width + 0.5) - 0.5) * board_width - 0.018;
		color *= 1.0 - 0.25 * fill(line, pixel);
	}
	ALBEDO = mix(color, frame_color.rgb, frame);
	EMISSION = glow_color.rgb * glow * (1.0 - frame);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
