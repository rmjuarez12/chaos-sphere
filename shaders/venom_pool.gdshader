shader_type spatial;
render_mode cull_disabled;
// A puddle of the giant serpent's venom, on a flat square. Before it's there: a mark that
// fills up until the drop comes down. SerpentVenom sets both.

#include "res://shaders/cel.gdshaderinc"

uniform vec4 venom_color : source_color = vec4(0.62, 0.2, 0.86, 1.0);
uniform vec4 rim_color : source_color = vec4(0.27, 0.06, 0.42, 1.0);
uniform vec4 bubble_color : source_color = vec4(0.93, 0.6, 1.0, 1.0);

// 0 = nothing, 1 = its full size.
instance uniform float amount : hint_range(0.0, 1.0) = 1.0;
// 0 = none, 1 = the drop is there.
instance uniform float mark : hint_range(0.0, 1.0) = 0.0;
instance uniform float seed = 0.0;

void fragment() {
	// 1 = where it hurts.
	vec2 p = (UV - 0.5) * 2.4;
	float turn = atan(p.y, p.x);
	float out_by = length(p);
	float edge = 1.0 + 0.05 * sin(turn * 5.0 + seed) + 0.035 * sin(turn * 9.0 - seed * 2.0 + TIME * 1.5);
	float size = edge * amount;
	bool is_pool = out_by < size;
	bool is_mark = mark > 0.0 && ((out_by < 1.0 && out_by > 0.9) || out_by < 0.9 * mark);
	if (!is_pool && !is_mark) {
		discard;
	}
	vec3 color = rim_color.rgb;
	if (is_pool && out_by < size - 0.1) {
		color = venom_color.rgb;
		// Bubbles that swell and burst.
		for (int i = 0; i < 6; i++) {
			float pick = float(i) * 2.4 + seed;
			float age = fract(TIME * 0.55 + float(i) * 0.37);
			vec2 at = vec2(cos(pick), sin(pick)) * (0.18 + 0.1 * float(i)) * amount;
			float gap = length(p - at) - 0.14 * sin(age * PI);
			if (gap < 0.0) {
				color = gap < -0.035 ? mix(venom_color.rgb, bubble_color.rgb, 0.45) : bubble_color.rgb;
			}
		}
	}
	ALBEDO = color * 0.35;
	EMISSION = color * 0.55;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
