shader_type spatial;
render_mode unshaded, cull_disabled;
// Lava running down: bright strands with patches of crust carried along.
// UV is in metres: across and down.

#include "res://shaders/ornament.gdshaderinc"

uniform vec4 glow_color : source_color = vec4(1.0, 0.7, 0.2, 1.0);
uniform vec4 hot_color : source_color = vec4(0.93, 0.33, 0.07, 1.0);
uniform vec4 crust_color : source_color = vec4(0.5, 0.1, 0.07, 1.0);
uniform float speed : hint_range(0.0, 20.0) = 3.0;

float random(float n) {
	return fract(sin(n * 12.99) * 437.58);
}

void fragment() {
	float pixel = fwidth(UV.x);
	vec3 color = hot_color.rgb;
	float wave = UV.x + 0.2 * sin(UV.y * 0.6 - TIME * 1.5 + UV.x * 0.4);
	for (int layer = 0; layer < 2; layer++) {
		float wide = layer == 0 ? 1.7 : 1.1;
		float lane = floor(wave / wide);
		float shift = random(lane + float(layer) * 31.0);
		float across = abs(wave - (lane + 0.5) * wide) - wide * (layer == 0 ? 0.32 : 0.13);
		float down = UV.y - TIME * speed * (0.8 + 0.4 * shift);
		float from_middle = abs(fract(down / 8.0 + shift) - 0.5) * 8.0 - 1.2 - shift * 1.6;
		// Rounded ends.
		float shape = max(across, across + from_middle * 0.2);
		color = mix(color, layer == 0 ? crust_color.rgb : glow_color.rgb, fill(shape, pixel));
	}
	ALBEDO = color;
}
