shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Falling water: strands of light and foam running down. UV is in metres:
// across and down.

#include "res://shaders/ornament.gdshaderinc"

uniform vec4 water_color : source_color = vec4(0.2, 0.63, 0.77, 0.9);
uniform vec4 light_color : source_color = vec4(0.55, 0.89, 0.92, 0.94);
uniform vec4 foam_color : source_color = vec4(0.95, 1.0, 1.0, 1.0);
uniform float speed : hint_range(0.0, 40.0) = 9.0;

float random(float n) {
	return fract(sin(n * 12.99) * 437.58);
}

void fragment() {
	float pixel = max(fwidth(UV.x), 0.002);
	vec4 color = water_color;
	for (int layer = 0; layer < 2; layer++) {
		float wide = layer == 0 ? 1.1 : 0.75;
		float lane = floor(UV.x / wide);
		float shift = random(lane + float(layer) * 31.0);
		float across = abs(UV.x - (lane + 0.5) * wide) - wide * (layer == 0 ? 0.3 : 0.14);
		float down = UV.y - TIME * speed * (0.8 + 0.4 * shift);
		float from_middle = abs(fract(down / 9.0 + shift) - 0.5) * 9.0 - 1.4 - shift * 2.0;
		color = mix(color, layer == 0 ? light_color : foam_color, fill(max(across, across + from_middle * 0.12), pixel));
	}
	// White where it goes over the edge.
	color = mix(color, foam_color, fill(UV.y - 0.35 - 0.12 * sin(UV.x * 3.0 + TIME * 2.0), pixel));
	ALBEDO = color.rgb;
	ALPHA = color.a;
}
