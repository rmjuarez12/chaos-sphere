shader_type spatial;
// The eye in the hilt of the Warden's sword: a slit that can be seen from both sides.

#include "res://shaders/cel.gdshaderinc"

uniform vec4 lid_color : source_color = vec4(0.75, 0.48, 0.16, 1.0);
uniform vec4 rim_color : source_color = vec4(0.4, 0.08, 0.72, 1.0);
uniform vec4 iris_color : source_color = vec4(0.92, 0.6, 1.0, 1.0);
uniform vec4 danger_color : source_color = vec4(1.0, 0.16, 0.24, 1.0);
// In the sword's space: along the blade, and half its size.
uniform float middle = 0.98;
uniform vec2 half_size = vec2(0.45, 0.37);

instance uniform float openness : hint_range(0.0, 1.0) = 1.0;
instance uniform float danger : hint_range(0.0, 1.0) = 0.0;

varying vec3 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec2 p = vec2(at.z - middle, at.y) / half_size;
	float pixel = max(length(fwidth(p)), 0.002) * 0.6;
	float lids = smoothstep(-pixel, pixel, openness * 1.3 * (1.0 - p.x * p.x) - abs(p.y) - 0.05);
	float iris = 1.0 - smoothstep(0.66 - pixel, 0.66 + pixel, length(p));
	float slit = smoothstep(1.0 - pixel * 5.0, 1.0 + pixel * 5.0, length(p / vec2(mix(0.16, 0.09, danger), 0.52)));
	vec3 light = mix(rim_color.rgb, mix(iris_color.rgb, danger_color.rgb, danger), iris) * slit;
	ALBEDO = lid_color.rgb * (1.0 - lids);
	EMISSION = light * lids;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
