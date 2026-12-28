shader_type spatial;
render_mode cull_disabled;
// Old sail with the expedition's peak on it. Its lower edge is in tatters, and
// there are a few holes in it. UV runs from the upper yard down.

#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/ornament.gdshaderinc"

uniform vec4 cloth_color : source_color = vec4(0.96, 0.92, 0.84, 1.0);
uniform vec4 shade_color : source_color = vec4(0.86, 0.8, 0.76, 1.0);
uniform vec4 sign_color : source_color = vec4(0.88, 0.27, 0.29, 1.0);
/// In metres.
uniform vec2 size = vec2(9.0, 6.0);
uniform float torn : hint_range(0.0, 1.0) = 0.35;
uniform float seed = 0.0;

float zigzag(float x) {
	return abs(fract(x) - 0.5) * 2.0;
}

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * size.x, UV.y * size.y);
	float pixel = length(fwidth(p)) * 0.7;
	float tatters = (zigzag(UV.x * 5.0 + seed) * 0.6 + zigzag(UV.x * 13.0 + seed * 3.0) * 0.4) * torn * size.y;
	float hole = length((p - vec2(sin(seed * 5.0 + 1.0) * size.x * 0.33, size.y * 0.28)) * vec2(1.0, 0.7)) - 0.55 * step(0.2, torn);
	if (p.y > size.y - tatters || hole < 0.0) {
		discard;
	}
	float lane = fract(UV.x * 6.0);
	vec3 color = mix(cloth_color.rgb, shade_color.rgb, fill(abs(lane - 0.5) * size.x / 6.0 - 0.06, pixel));
	float across = p.x / size.y * 2.4;
	float up = 0.72 - UV.y;
	float peak = max(0.5 - 1.1 * abs(across + 0.12), 0.34 - 1.1 * abs(across - 0.3));
	float shape = max(-up, up - peak) * size.y * 0.6;
	color = mix(color, sign_color.rgb, fill(shape, pixel));
	ALBEDO = color;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
