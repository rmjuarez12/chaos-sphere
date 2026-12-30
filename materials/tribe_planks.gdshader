shader_type spatial;
// Planks next to each other, across a walk that runs along local Z; or canes
// standing side by side in the wall of a round hut.

#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/ornament.gdshaderinc"

uniform vec4 plank_color : source_color = vec4(0.8, 0.58, 0.36, 1.0);
uniform vec4 other_color : source_color = vec4(0.71, 0.49, 0.3, 1.0);
uniform vec4 gap_color : source_color = vec4(0.36, 0.22, 0.15, 1.0);
uniform float plank_width : hint_range(0.1, 5.0) = 0.62;
uniform bool is_round = false;
// Half the size of the walk; StagePiece sets it.
instance uniform vec3 half_size = vec3(1000.0);

varying vec3 local_position;
varying vec3 local_normal;

float random(float n) {
	return fract(sin(n * 12.99) * 437.58);
}

void vertex() {
	local_position = VERTEX;
	local_normal = NORMAL;
}

void fragment() {
	float pixel = length(fwidth(local_position)) * 0.7;
	float along = local_position.z;
	if (is_round) {
		along = atan(local_position.x, local_position.z) * length(local_position.xz);
	}
	float plank = floor(along / plank_width);
	float side = (0.5 - abs(fract(along / plank_width) - 0.5)) * plank_width;
	vec3 color = mix(plank_color.rgb, other_color.rgb, step(0.5, random(plank + 3.0)));
	float gap = fill(side - 0.035, pixel);
	if (!is_round && local_normal.y > 0.5) {
		// Nails, one at either end of a plank.
		float nail = length(vec2(half_size.x - abs(local_position.x) - 0.22, plank_width * 0.5 - side)) - 0.05;
		gap = max(gap, fill(nail, pixel));
	}
	// Far away the gaps would only shimmer.
	color = mix(color, gap_color.rgb, gap * (1.0 - smoothstep(0.08, 0.3, pixel)));
	ALBEDO = color;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
