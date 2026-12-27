shader_type spatial;
// Wall of logs that lie on top of each other, with dark gaps in between.

#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/ornament.gdshaderinc"

uniform vec4 wood_color : source_color = vec4(0.68, 0.45, 0.3, 1.0);
uniform vec4 shade_color : source_color = vec4(0.55, 0.34, 0.25, 1.0);
uniform vec4 gap_color : source_color = vec4(0.33, 0.21, 0.21, 1.0);
/// Height of a log.
uniform float log_height = 0.46;

varying float up;

void vertex() {
	up = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y - NODE_POSITION_WORLD.y;
}

void fragment() {
	float pixel = fwidth(up) * 0.7;
	float place = fract(up / log_height) * log_height;
	vec3 color = mix(wood_color.rgb, shade_color.rgb, fill(place - log_height * 0.34, pixel));
	float gap = min(place, log_height - place) - 0.035;
	color = mix(color, gap_color.rgb, fill(gap, pixel));
	ALBEDO = color;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
