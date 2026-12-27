shader_type spatial;
render_mode unshaded, shadows_disabled;
// Shallow river: streaks that run along with the current, faster in the middle,
// and foam along the banks. UV is in metres: across and along.

#include "res://shaders/ornament.gdshaderinc"

uniform vec4 water_color : source_color = vec4(0.16, 0.6, 0.72, 0.86);
uniform vec4 deep_color : source_color = vec4(0.1, 0.46, 0.64, 0.9);
uniform vec4 light_color : source_color = vec4(0.45, 0.85, 0.88, 0.95);
uniform vec4 foam_color : source_color = vec4(0.93, 1.0, 0.98, 1.0);
// River sets these.
instance uniform float half_width = 4.0;
instance uniform float speed = 6.0;

float random(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Rounded dashes in lanes; each lane has its own rhythm.
float streaks(vec2 uv, float wide, float every, float seed) {
	float lane = floor(uv.x / wide);
	float shift = random(vec2(lane, seed));
	float bank = clamp(abs((lane + 0.5) * wide) / half_width, 0.0, 1.0);
	float along = uv.y - TIME * speed * mix(1.0, 0.4, bank) * (0.85 + 0.3 * shift) + shift * every;
	float cell = floor(along / every);
	float size = mix(0.5, every * 0.3, random(vec2(lane * 3.0 + cell, seed + 4.0)));
	vec2 q = vec2(uv.x - (lane + 0.5) * wide + 0.12 * sin(along * 1.3 + shift * 9.0), max(abs((fract(along / every) - 0.5) * every) - size, 0.0));
	return length(q * vec2(1.0, 0.5)) - wide * 0.13;
}

void fragment() {
	float pixel = length(fwidth(UV)) * 0.7;
	float side = half_width - abs(UV.x);
	float wave = 0.16 * sin(UV.y * 1.1 - TIME * 2.0) + 0.1 * sin(UV.y * 2.7 - TIME * 3.4 + UV.x);
	vec4 color = mix(deep_color, water_color, fill(side - half_width * 0.42 + wave * 2.0, pixel));
	color = mix(color, light_color, fill(streaks(UV, 0.9, 5.5, 1.0), pixel));
	color = mix(color, foam_color, fill(streaks(UV + vec2(0.4, 0.0), 1.7, 9.0, 7.0), pixel));
	color = mix(color, foam_color, fill(side - 0.2 - wave, pixel));
	ALBEDO = color.rgb;
	ALPHA = color.a;
}
