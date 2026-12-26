shader_type spatial;
// Wood of a fallen trunk, inside or outside: long wavy grain, with moss on some
// of it. UV is in metres: around the trunk, and along it.

#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/ornament.gdshaderinc"
#include "res://materials/mist.gdshaderinc"

uniform vec4 wood_color : source_color = vec4(0.85, 0.62, 0.38, 1.0);
uniform vec4 grain_color : source_color = vec4(0.72, 0.47, 0.27, 1.0);
uniform vec4 moss_color : source_color = vec4(0.42, 0.68, 0.27, 1.0);
/// Metres from one groove to the next, and half a groove's width.
uniform float grain_spacing = 0.8;
uniform float grain_width = 0.05;
/// Higher = more of it.
uniform float moss_amount = 0.0;

void fragment() {
	float pixel = length(fwidth(UV)) * 0.7;
	float lane = UV.x / grain_spacing + 0.16 * sin(UV.y * 0.6 + floor(UV.x) * 1.7) + 0.06 * sin(UV.y * 1.7);
	float groove = abs(fract(lane) - 0.5) * grain_spacing - grain_width * (1.0 + 0.8 * sin(UV.y * 0.9 + floor(lane) * 2.4));
	float detail = 1.0 - smoothstep(0.1, 0.6, pixel);
	vec3 color = mix(wood_color.rgb, grain_color.rgb, fill(groove, pixel) * mix(0.3, 1.0, detail));
	float moss = sin(UV.y * 0.55 + UV.x * 0.9) + 0.5 * sin(UV.y * 1.6 - UV.x * 1.9) - 1.5 + moss_amount;
	color = mix(color, moss_color.rgb, fill(-moss, pixel * 1.5));
	float mist = mist_at(VERTEX);
	ALBEDO = color * (1.0 - mist);
	EMISSION = mist_color * mist;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
