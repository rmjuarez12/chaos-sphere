shader_type spatial;
// Glowing line on the floor: a band of diamonds between two edges.
// Made for a thin box along X.

#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/ornament.gdshaderinc"

uniform vec4 color : source_color = vec4(1.0, 0.6, 0.15, 1.0);
uniform vec4 back_color : source_color = vec4(0.17, 0.18, 0.3, 1.0);
uniform float glow : hint_range(0.0, 2.0) = 0.5;
uniform float half_depth : hint_range(0.05, 5.0) = 0.3;

varying vec3 local_position;

void vertex() {
	local_position = VERTEX;
}

void fragment() {
	vec2 p = local_position.xz;
	float pixel = length(fwidth(p)) * 0.7;
	float spacing = half_depth * 2.0;
	vec2 q = vec2((fract(p.x / spacing) - 0.5) * spacing, p.y);
	float diamond = (abs(q.x) + abs(q.y) - half_depth * 0.62) * 0.7071;
	float hole = (abs(q.x) + abs(q.y) - half_depth * 0.24) * 0.7071;
	float lit = max(fill(max(diamond, -hole), pixel), fill(half_depth * 0.76 - abs(p.y), pixel));
	ALBEDO = mix(back_color.rgb, color.rgb, lit);
	EMISSION = color.rgb * lit * glow;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
