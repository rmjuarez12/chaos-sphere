shader_type spatial;
// Crown of a jungle tree: overlapping clumps of leaves, lighter along the top.

#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/ornament.gdshaderinc"
#include "res://materials/mist.gdshaderinc"

uniform vec4 leaf_color : source_color = vec4(0.25, 0.56, 0.27, 1.0);
uniform vec4 light_color : source_color = vec4(0.47, 0.75, 0.3, 1.0);
uniform vec4 deep_color : source_color = vec4(0.13, 0.38, 0.27, 1.0);
uniform float clump_size : hint_range(0.2, 10.0) = 1.7;

varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

float random(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Rows of round clumps, each over the one below: x = share of light, y = edge.
vec3 clumps(vec2 p, float pixel) {
	vec3 color = deep_color.rgb;
	float row = floor(p.y);
	for (float i = 1.0; i >= -1.0; i--) {
		float r = row + i;
		float x = p.x + mod(r, 2.0) * 0.5;
		float cell = floor(x);
		vec2 q = vec2(fract(x) - 0.5, p.y - r - 0.1);
		float size = 0.62 + 0.12 * random(vec2(cell, r));
		float shape = length(q * vec2(1.0, 0.8)) - size;
		vec3 tone = random(vec2(cell, r + 7.0)) < 0.3 ? mix(leaf_color.rgb, deep_color.rgb, 0.35) : leaf_color.rgb;
		tone = mix(tone, light_color.rgb, fill(length(q * vec2(1.0, 0.8) + vec2(0.1, -0.22)) - size * 0.55, pixel) * 0.8);
		color = mix(color, deep_color.rgb, fill(shape - 0.06, pixel));
		color = mix(color, tone, fill(shape, pixel));
	}
	return color;
}

void fragment() {
	// Seen from the side they hang in rows; seen from above or below they lie flat.
	vec3 share = pow(abs(world_normal), vec3(4.0));
	vec2 p = share.y > max(share.x, share.z) ? world_position.xz : (share.x > share.z ? world_position.zy : world_position.xy);
	p /= clump_size;
	float pixel = length(fwidth(world_position)) / clump_size * 0.7;
	float detail = 1.0 - smoothstep(0.12, 0.4, pixel);
	vec3 color = mix(leaf_color.rgb, clumps(p, pixel), detail);
	float mist = mist_at(VERTEX);
	ALBEDO = color * (1.0 - mist);
	EMISSION = mist_color * mist;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
