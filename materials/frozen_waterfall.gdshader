shader_type spatial;
render_mode cull_disabled;
// Frozen water: strands in a few flat blues with white streaks, all running
// down. UV is in metres: across and down.

#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/ornament.gdshaderinc"

uniform vec4 water_color : source_color = vec4(0.42, 0.74, 0.96, 1.0);
uniform vec4 deep_color : source_color = vec4(0.27, 0.55, 0.88, 1.0);
uniform vec4 streak_color : source_color = vec4(0.88, 0.97, 1.0, 1.0);

float random(float n) {
	return fract(sin(n * 12.99) * 437.58);
}

void fragment() {
	float pixel = fwidth(UV.x);
	vec3 color = water_color.rgb;
	float wave = UV.x + 0.25 * sin(UV.y * 0.5 + UV.x * 0.3);
	for (int layer = 0; layer < 2; layer++) {
		float wide = layer == 0 ? 2.3 : 1.4;
		float lane = floor(wave / wide);
		float shift = random(lane + float(layer) * 31.0);
		float across = abs(wave - (lane + 0.5) * wide) - wide * (layer == 0 ? 0.3 : 0.07);
		float from_middle = abs(fract(UV.y / 13.0 + shift) - 0.5) * 13.0 - 2.0 - shift * 3.0;
		// Rounded ends.
		float shape = max(across, across + from_middle * 0.12);
		color = mix(color, layer == 0 ? deep_color.rgb : streak_color.rgb, fill(shape, pixel));
	}
	ALBEDO = color;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
