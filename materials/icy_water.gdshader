shader_type spatial;
// Cold water that is only starting to freeze: dark, with small waves, and thin
// plates of ice that drift on it with wide gaps in between. Nothing here looks
// like it could carry a ball. Far away it fades into the haze of the sky.

#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/ornament.gdshaderinc"
#include "res://shaders/ice_cracks.gdshaderinc"

uniform vec4 water_color : source_color = vec4(0.07, 0.36, 0.6, 1.0);
uniform vec4 deep_color : source_color = vec4(0.04, 0.28, 0.52, 1.0);
uniform vec4 wave_color : source_color = vec4(0.36, 0.72, 0.88, 1.0);
uniform vec4 ice_color : source_color = vec4(0.5, 0.8, 0.92, 1.0);
uniform vec4 rim_color : source_color = vec4(0.88, 0.98, 1.0, 1.0);
uniform vec4 haze_color : source_color = vec4(0.74, 0.95, 0.96, 1.0);
/// Metres across a plate, with the gap around it.
uniform float plate_size = 5.5;
/// Share of the places with a plate in them.
uniform float ice_share : hint_range(0.0, 1.0) = 0.42;
/// Where the haze begins and where it hides everything.
uniform vec2 haze_range = vec2(90.0, 330.0);
// LavaPool sets it: which way it all drifts, in m/s.
instance uniform vec2 flow = vec2(0.0);

varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Short dashes of light on the waves, which come and go.
float waves(vec2 p, float pixel) {
	vec2 size = vec2(6.0, 2.2);
	float row = floor(p.y / size.y);
	p.x += hash2(vec2(row, 5.0)).x * size.x;
	vec2 cell = vec2(floor(p.x / size.x), row);
	vec2 random = hash2(cell + 40.0);
	vec2 q = (fract(p / size) - 0.5) * size;
	q.y += 0.18 * sin(q.x * 2.4) + (random.y - 0.5) * 0.9;
	float wide = 1.5 * sin(TIME * 0.7 + random.x * TAU) * step(0.35, random.y);
	return fill(max(abs(q.x) - wide, abs(q.y) - 0.07), pixel) * step(0.05, wide);
}

void fragment() {
	vec2 p = place.xz + vec2(sin(TIME * 0.35 + place.z * 0.05), cos(TIME * 0.28 + place.x * 0.06)) * 0.35;
	float pixel = length(fwidth(place.xz)) * 0.7;
	float swell = sin(p.x * 0.11 + sin(p.y * 0.08) * 2.0 + TIME * 0.12) + sin(p.y * 0.15 - TIME * 0.1);
	vec3 color = mix(water_color.rgb, deep_color.rgb, fill(swell * 3.0, pixel));
	color = mix(color, wave_color.rgb, waves(p, pixel) * (1.0 - smoothstep(0.1, 0.5, pixel)));

	vec3 color_below = color;
	vec2 piece = pieces((p - flow * TIME) / plate_size);
	// From the edge of the plate inwards; every plate has its own size.
	float inside = piece.x * plate_size - 0.3 - fract(piece.y * 17.0) * 0.5;
	float has_plate = step(piece.y, ice_share);
	color = mix(color, rim_color.rgb, fill(-inside, pixel) * has_plate);
	// Thin enough for the dark water to show through.
	color = mix(color, mix(color_below, ice_color.rgb, 0.68), fill(0.13 - inside, pixel) * has_plate);

	float haze = smoothstep(haze_range.x, haze_range.y, distance(place, CAMERA_POSITION_WORLD));
	ALBEDO = color * (1.0 - haze);
	EMISSION = haze_color.rgb * haze;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
