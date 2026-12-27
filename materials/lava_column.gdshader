shader_type spatial;
render_mode unshaded;
// Lava shooting up: bright strands with patches of crust, all moving upward. In
// metres on every side of a box, however far it is stretched upward.

#include "res://shaders/ornament.gdshaderinc"

uniform vec4 glow_color : source_color = vec4(1.0, 0.7, 0.2, 1.0);
uniform vec4 hot_color : source_color = vec4(0.93, 0.33, 0.07, 1.0);
uniform vec4 crust_color : source_color = vec4(0.5, 0.1, 0.07, 1.0);
uniform float speed : hint_range(0.0, 20.0) = 5.0;

varying vec3 local_position;
varying vec3 local_normal;

void vertex() {
	// From the top down, so that the pattern keeps still while the column grows.
	local_position = vec3(VERTEX.x, (VERTEX.y - 0.5) * length(MODEL_MATRIX[1].xyz), VERTEX.z);
	local_normal = NORMAL;
}

float random(float n) {
	return fract(sin(n * 12.99) * 437.58);
}

void fragment() {
	vec2 at = vec2(abs(local_normal.x) > 0.5 ? local_position.z + 20.0 : local_position.x, -local_position.y);
	float pixel = fwidth(at.x) + fwidth(at.y);
	vec3 color = hot_color.rgb;
	float wave = at.x + 0.2 * sin(at.y * 0.9 + TIME * 2.0);
	for (int layer = 0; layer < 2; layer++) {
		float wide = layer == 0 ? 1.3 : 0.9;
		float lane = floor(wave / wide);
		float shift = random(lane + float(layer) * 31.0);
		float across = abs(wave - (lane + 0.5) * wide) - wide * (layer == 0 ? 0.3 : 0.14);
		float up = at.y + TIME * speed * (0.8 + 0.4 * shift);
		float from_middle = abs(fract(up / 5.0 + shift) - 0.5) * 5.0 - 0.8 - shift;
		// Rounded ends.
		float shape = max(across, across + from_middle * 0.25);
		color = mix(color, layer == 0 ? crust_color.rgb : glow_color.rgb, fill(shape, pixel));
	}
	ALBEDO = color;
}
