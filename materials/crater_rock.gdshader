shader_type spatial;
// Wall of a volcano's crater: layers of dark rock, with streams of lava running
// down. UV is in metres: around and up.

#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/ornament.gdshaderinc"

uniform vec4 rock_color : source_color = vec4(0.3, 0.17, 0.24, 1.0);
uniform vec4 layer_color : source_color = vec4(0.24, 0.13, 0.21, 1.0);
uniform vec4 lava_color : source_color = vec4(0.95, 0.36, 0.08, 1.0);
uniform vec4 glow_color : source_color = vec4(1.0, 0.72, 0.2, 1.0);
// Metres between two places where a stream may be.
uniform float stream_spacing : hint_range(4.0, 80.0) = 19.0;
uniform float flow_speed : hint_range(0.0, 10.0) = 1.6;

float random(float n) {
	return fract(sin(n * 12.99) * 437.58);
}

void fragment() {
	float pixel = length(fwidth(UV)) * 0.7;
	float wave = UV.y + sin(UV.x * 0.35) * 0.8 + sin(UV.x * 0.9) * 0.3;
	vec3 color = mix(rock_color.rgb, layer_color.rgb, fill(abs(fract(wave / 5.0) - 0.5) * 5.0 - 1.1, pixel));
	float lane = floor(UV.x / stream_spacing);
	float chance = random(lane + 3.0);
	float across = abs(UV.x - (lane + 0.3 + 0.4 * chance) * stream_spacing - sin(UV.y * 0.45 + chance * 9.0) * 0.7);
	// Wider toward the bottom.
	float wide = mix(2.3, 0.9, clamp(UV.y / 26.0, 0.0, 1.0)) * (0.7 + chance * 0.6);
	float stream = fill(across - wide, pixel) * step(0.35, chance) * step(UV.y, 14.0 + chance * 14.0);
	float streak = sin(UV.x * 5.0 + sin(UV.y * 0.8 + TIME * flow_speed) * 1.2) * sin((UV.y + TIME * flow_speed) * 1.1 + UV.x);
	vec3 lava = mix(lava_color.rgb, glow_color.rgb, clamp((streak - 0.25) * 12.0, 0.0, 1.0));
	ALBEDO = mix(color, vec3(0.0), stream);
	EMISSION = lava * stream;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
