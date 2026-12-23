shader_type spatial;
// Soft snow: white with a few round hollows and glints, which stay in place so
// that rolling speed is easy to read.

#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/ornament.gdshaderinc"

uniform vec4 snow_color : source_color = vec4(0.99, 0.99, 1.0, 1.0);
uniform vec4 hollow_color : source_color = vec4(0.72, 0.82, 0.97, 1.0);
uniform vec4 edge_color : source_color = vec4(0.66, 0.78, 0.96, 1.0);
uniform float hollow_spacing : hint_range(0.3, 4.0) = 0.9;

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 cell) {
	uvec2 n = uvec2(ivec2(round(cell)) + 32768);
	uint h = n.x * 1664525u + n.y * 1013904223u;
	h = (h ^ (h >> 15u)) * 2246822519u;
	return float((h ^ (h >> 13u)) & 65535u) / 65536.0;
}

void fragment() {
	vec2 p = world_position.xz / hollow_spacing;
	float pixel = length(fwidth(p)) * 0.7;
	vec2 cell = floor(p);
	vec2 q = fract(p) - 0.5 - (vec2(hash(cell), hash(cell + 40.0)) - 0.5) * 0.5;
	float radius = mix(0.08, 0.2, hash(cell + 80.0));
	// A crescent: a round hollow, lit again on one side.
	float hollow = max(length(q * vec2(1.0, 1.4)) - radius, radius * 0.95 - length((q - vec2(0.05, 0.05)) * vec2(1.0, 1.4)));
	float detail = 1.0 - smoothstep(0.1, 0.4, pixel);
	vec3 color = mix(snow_color.rgb, hollow_color.rgb, fill(hollow, pixel) * detail * step(0.35, hash(cell + 120.0)));
	// COLOR.r is 1 around the edge.
	color = mix(color, edge_color.rgb, step(0.5, COLOR.r));
	ALBEDO = color;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
