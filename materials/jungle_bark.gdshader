shader_type spatial;
// Bark of the giant trees: long wavy grooves, and moss on some of it.

#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/ornament.gdshaderinc"
#include "res://materials/mist.gdshaderinc"

uniform vec4 bark_color : source_color = vec4(0.5, 0.33, 0.24, 1.0);
uniform vec4 groove_color : source_color = vec4(0.33, 0.2, 0.18, 1.0);
uniform vec4 moss_color : source_color = vec4(0.36, 0.6, 0.25, 1.0);

varying vec3 world_position;
varying float turn;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Around the trunk in metres, from its own middle.
	vec3 middle = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec2 out_of = world_position.xz - middle.xz;
	float radius = max(length(out_of), 0.1);
	float count = max(floor(radius * TAU / 1.3), 5.0);
	float around = atan(out_of.y, out_of.x) / TAU * count;
	float up = world_position.y;
	float pixel = length(fwidth(world_position)) * 0.7;
	float detail = 1.0 - smoothstep(0.1, 0.6, pixel);
	float lane = around + 0.22 * sin(up * 0.7 + around) + 0.1 * sin(up * 1.9);
	float groove = (abs(fract(lane) - 0.5) - 0.13 - 0.07 * sin(up * 1.3 + floor(lane) * 2.4)) * radius * TAU / count;
	vec3 color = mix(bark_color.rgb, groove_color.rgb, fill(groove, pixel) * mix(0.35, 1.0, detail));
	float moss = sin(up * 0.5 + around * TAU / count * 2.0) + 0.5 * sin(up * 1.7 + around * TAU / count * 5.0) - 0.95;
	color = mix(color, moss_color.rgb, fill(-moss, pixel * 1.5));
	float mist = mist_at(VERTEX);
	ALBEDO = color * (1.0 - mist);
	EMISSION = mist_color * mist;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
