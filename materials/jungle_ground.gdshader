shader_type spatial;
render_mode unshaded;
// The sea of treetops far below a jungle stage: round crowns with a light and a
// dark side, fading into the mist.

#include "res://shaders/ornament.gdshaderinc"
#include "res://materials/mist.gdshaderinc"

uniform vec4 leaf_color : source_color = vec4(0.1, 0.3, 0.24, 1.0);
uniform vec4 light_color : source_color = vec4(0.17, 0.42, 0.28, 1.0);
uniform vec4 deep_color : source_color = vec4(0.05, 0.17, 0.18, 1.0);
uniform float crown_size : hint_range(1.0, 50.0) = 9.0;

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec2 random2(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}

void fragment() {
	vec2 p = world_position.xz / crown_size;
	float pixel = length(fwidth(p)) * 0.7;
	vec2 cell = floor(p);
	vec3 color = deep_color.rgb;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 at = cell + vec2(float(x), float(y));
			vec2 chance = random2(at);
			vec2 q = p - at - 0.5 - (chance - 0.5) * 0.5;
			float turn = atan(q.y, q.x);
			float size = mix(0.5, 0.72, chance.x) + 0.04 * sin(turn * 7.0 + chance.y * 9.0);
			float shape = length(q) - size;
			color = mix(color, deep_color.rgb, fill(shape - 0.05, pixel));
			color = mix(color, leaf_color.rgb, fill(shape, pixel));
			color = mix(color, light_color.rgb, fill(length(q + vec2(0.1, -0.12)) - size * 0.55, pixel));
		}
	}
	ALBEDO = mix(color, mist_color, mist_at(VERTEX));
}
