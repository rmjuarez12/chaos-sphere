shader_type spatial;
render_mode unshaded, cull_disabled;
// Lava that pours down its way, up to `front`: a thick stream with a round nose.
// UV is in metres: across from the middle, and along the way.

#include "res://shaders/ornament.gdshaderinc"

uniform vec4 glow_color : source_color = vec4(1.0, 0.78, 0.28, 1.0);
uniform vec4 hot_color : source_color = vec4(0.95, 0.36, 0.07, 1.0);
uniform vec4 crust_color : source_color = vec4(0.5, 0.1, 0.07, 1.0);
// LavaFlood sets these.
uniform float front = 0.0;
uniform float height = 2.2;
// How fast the pattern runs along the way.
uniform float speed : hint_range(0.0, 20.0) = 6.0;

varying float behind;

void vertex() {
	// The middle runs ahead, in tongues.
	float tongues = 0.5 * sin(UV.x * 1.7 + TIME * 3.0) + 0.3 * sin(UV.x * 3.1 - TIME * 4.0);
	behind = front - UV.y - UV.x * UV.x * 0.09 + min(tongues, 0.0);
	float waves = 0.16 * sin(UV.y * 0.9 - TIME * 5.0) + 0.1 * sin(UV.x * 1.4 + UV.y * 0.5 + TIME * 3.0);
	float full = 1.0 - exp(-max(behind, 0.0) * 1.1);
	VERTEX += NORMAL * (height + waves) * full;
}

float random(float n) {
	return fract(sin(n * 12.99) * 437.58);
}

void fragment() {
	if (behind < 0.0) {
		discard;
	}
	float pixel = fwidth(UV.x) + fwidth(UV.y) * 0.3;
	vec3 color = hot_color.rgb;
	float wave = UV.x + 0.25 * sin(UV.y * 0.6 - TIME * 2.0) + 40.0;
	for (int layer = 0; layer < 2; layer++) {
		float wide = layer == 0 ? 1.7 : 1.1;
		float lane = floor(wave / wide);
		float shift = random(lane + float(layer) * 31.0);
		float across = abs(wave - (lane + 0.5) * wide) - wide * (layer == 0 ? 0.32 : 0.13);
		float along = UV.y - TIME * speed * (0.8 + 0.4 * shift);
		float from_middle = abs(fract(along / 8.0 + shift) - 0.5) * 8.0 - 1.2 - shift * 1.6;
		float shape = max(across, across + from_middle * 0.2);
		color = mix(color, layer == 0 ? crust_color.rgb : glow_color.rgb, fill(shape, pixel));
	}
	// White-hot at the nose.
	ALBEDO = mix(glow_color.rgb, color, step(0.55, behind));
}
