shader_type spatial;
// The snow of an avalanche, on a strip along its way (see SnowWake): a breaking wave at its
// front, and behind it the heaps that stay. Nothing is there ahead of the front.
render_mode cull_disabled;
#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/snow_shape.gdshaderinc"

uniform vec4 color : source_color = vec4(0.97, 0.99, 1.0, 1.0);
uniform vec4 shade_color : source_color = vec4(0.66, 0.81, 0.97, 1.0);
// Metres along the way.
uniform float front = 0.0;
uniform float half_width = 8.5;
uniform float crest_height = 7.0;
// From the front until it has settled.
uniform float wave_length = 30.0;
uniform float settled_depth = 1.7;

// UV: across (-1 to 1) and along the way, in metres. COLOR: how much stays there, and
// how wide, compared with half_width.
varying float along;
varying float stays;
varying float height;
varying float settled;

// Height over the floor.
float get_height(float across, float at, float stay) {
	float behind = front - at;
	float rest = smoothstep(wave_length * 0.25, wave_length, behind);
	float dome = sqrt(max(1.0 - across * across, 0.0));
	// Rolls down its face while it moves, and lies still once it has settled.
	float boil = snow_noise(vec2(across * 4.0, at * 0.45 + TIME * 1.6)) * 1.7 + snow_noise(vec2(across * 9.0 + 7.0, at + TIME * 2.6)) * 0.7;
	float wave = smoothstep(-1.5, 3.5, behind) * (crest_height * (1.0 - 0.45 * smoothstep(4.0, wave_length, behind)) * dome + (boil - 1.2) * dome);
	float heaps = snow_noise(vec2(across * 2.6, at * 0.22)) * 1.1 + snow_noise(vec2(across * 6.0 + 3.0, at * 0.7)) * 0.5;
	float lying = settled_depth * (0.25 + heaps) * pow(dome, 0.7) * stay;
	return mix(wave, lying, rest) - 1.6 * smoothstep(0.9, 1.0, abs(across)) * rest;
}

void vertex() {
	float across = UV.x;
	along = UV.y;
	stays = COLOR.r;
	settled = smoothstep(wave_length * 0.25, wave_length, front - along);
	vec3 up = NORMAL;
	vec3 side = TANGENT.xyz;
	vec3 ahead = cross(up, side);
	float width = half_width * mix(1.0, COLOR.g, settled);
	height = get_height(across, along, stays);
	float to_side = get_height(clamp(across + 0.07, -1.0, 1.0), along, stays) - get_height(clamp(across - 0.07, -1.0, 1.0), along, stays);
	float to_front = get_height(across, along + 0.5, stays) - get_height(across, along - 0.5, stays);
	VERTEX += side * across * width + up * height;
	NORMAL = normalize(up - side * to_side / (0.14 * width) - ahead * to_front);
}

void fragment() {
	// Ragged at the front, and where nothing stays.
	float ragged = snow_noise(vec2(along * 1.3, UV.x * 7.0));
	if (along > front + 0.6 - ragged * 1.6 || (settled > 0.35 && stays < 0.25 + ragged * 0.5)) {
		discard;
	}
	vec3 normal = normalize((INV_VIEW_MATRIX * vec4(NORMAL * (FRONT_FACING ? 1.0 : -1.0), 0.0)).xyz);
	// Steep parts are blue, with streaks that run down the front.
	float streak = snow_noise(vec2(UV.x * 16.0, (along - TIME * 5.0 * (1.0 - settled)) * 0.5));
	float shade = step(normal.y, 0.42 + (streak - 0.5) * 0.5);
	ALBEDO = mix(color.rgb, shade_color.rgb, shade);
	// A roughness of 0 keeps the ink lines to its outline (see ink_outline).
	ROUGHNESS = 0.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
