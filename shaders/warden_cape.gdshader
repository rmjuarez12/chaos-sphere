shader_type spatial;
render_mode cull_disabled;
// The Warden's cape: the cloth of its banners, with their eye on it, torn at its hem.

#include "res://shaders/cel.gdshaderinc"

uniform vec4 cloth_color : source_color = vec4(0.36, 0.13, 0.5, 1.0);
uniform vec4 fold_color : source_color = vec4(0.27, 0.09, 0.4, 1.0);
uniform vec4 lining_color : source_color = vec4(0.62, 0.12, 0.3, 1.0);
uniform vec4 border_color : source_color = vec4(0.95, 0.68, 0.24, 1.0);
// Width and length in metres.
uniform vec2 size = vec2(4.0, 6.0);
// What's left of it.
instance uniform float rest : hint_range(0.1, 1.0) = 1.0;

float fill(float distance_to, float pixel) {
	return 1.0 - smoothstep(-pixel, pixel, distance_to);
}

// Jagged, from 0 to 1.
float tear(float x) {
	float big = abs(fract(x * 1.9 + 0.2) - 0.5) * 2.0;
	float small = abs(fract(x * 4.7 + 0.13) - 0.5) * 2.0;
	return 0.62 * big + 0.38 * small;
}

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * size.x, UV.y * size.y);
	float pixel = max(length(fwidth(p)) * 0.7, 0.002);
	float across = UV.x * 4.0;
	float low = size.y * rest * (0.985 - 0.2 * tear(across) - 0.1 * step(0.62, fract(across * 0.73 + 0.3)));
	// Two holes.
	float hole = min(length((p - vec2(-1.1, 4.1)) * mat2(vec2(0.9, 0.4), vec2(-0.4, 0.5))) - 0.14, length((p - vec2(1.35, 3.2)) * mat2(vec2(0.8, -0.5), vec2(0.3, 0.45))) - 0.1);
	if (p.y > low || hole < 0.0) {
		discard;
	}
	vec3 color = mix(cloth_color.rgb, fold_color.rgb, step(0.35, sin(p.x * 5.0 + sin(p.y * 0.9) * 0.6)));
	float border = size.x * 0.5 - abs(p.x) - 0.16;
	color = mix(color, border_color.rgb, fill(border, pixel));
	// The eye, as on its banners.
	vec2 e = (p - vec2(0.0, 2.4)) / vec2(1.05, 0.62);
	float lid = abs(e.y) - (1.0 - pow(abs(e.x), 1.7));
	float mark = max(abs(lid + 0.16) - 0.16, abs(e.x) - 1.0);
	mark = min(mark, length((p - vec2(0.0, 2.4)) / vec2(0.55, 1.0)) - 0.34);
	color = mix(color, border_color.rgb, fill(mark, pixel * 1.6) * step(0.6, rest));
	ALBEDO = FRONT_FACING ? color : lining_color.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
