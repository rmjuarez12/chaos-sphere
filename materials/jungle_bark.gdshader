shader_type spatial;
// Bark of the giant trees: long wavy grooves, and moss on some of it.

#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/ornament.gdshaderinc"
#include "res://materials/mist.gdshaderinc"

uniform vec4 bark_color : source_color = vec4(0.5, 0.33, 0.24, 1.0);
uniform vec4 groove_color : source_color = vec4(0.33, 0.2, 0.18, 1.0);
uniform vec4 moss_color : source_color = vec4(0.36, 0.6, 0.25, 1.0);

// Metres from its own middle, upright: the pattern sticks to a tree that falls over.
varying vec3 place;
varying vec3 facing;

void vertex() {
	place = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	facing = NORMAL;
}

void fragment() {
	// Around the trunk in metres.
	vec2 out_of = place.xz;
	float radius = max(length(out_of), 0.1);
	float count = max(floor(radius * TAU / 1.3), 5.0);
	float around = atan(out_of.y, out_of.x) / TAU * count;
	float up = place.y;
	// Through the wall of a hollow trunk, at its openings: there the grooves follow the edge.
	// Going around the middle, their number would change along the way, in hard steps.
	if (abs(dot(normalize(facing.xz + vec2(1e-5)), out_of / radius)) < 0.5 && facing.y < 0.7) {
		up += atan(out_of.y, out_of.x) * 14.0;
		around = radius / 1.3;
		count = radius * TAU / 1.3;
	}
	float pixel = length(fwidth(place)) * 0.7;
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
