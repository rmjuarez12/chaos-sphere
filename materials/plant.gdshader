shader_type spatial;
// Skin and mouth of a snapping plant: darker toward its middle, with veins that
// fan out from there, and spots. UV.x is how far out it is (1 = the edge),
// UV.y how far around (0 to 1).

#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/ornament.gdshaderinc"

uniform vec4 edge_color : source_color = vec4(1.0, 0.45, 0.58, 1.0);
uniform vec4 middle_color : source_color = vec4(0.72, 0.1, 0.32, 1.0);
uniform vec4 vein_color : source_color = vec4(0.8, 0.16, 0.38, 1.0);
uniform vec4 spot_color : source_color = vec4(1.0, 0.72, 0.72, 1.0);
/// Where the middle's colour ends.
uniform float middle_size = 0.42;
uniform float veins = 9.0;
/// 0 = none.
uniform float spot_size = 0.05;
uniform vec4 alarm_color : source_color = vec4(1.0, 0.75, 0.2, 1.0);
// SnappingPlant sets it while it's about to snap.
instance uniform float alarm = 0.0;

void fragment() {
	float pixel = length(fwidth(UV)) * 0.7;
	float around = UV.y * veins;
	float wave = 0.05 * cos(around * TAU);
	vec3 color = mix(edge_color.rgb, middle_color.rgb, fill(UV.x - middle_size - wave, pixel));
	// Thinner toward the edge, where they end.
	float vein = max((abs(fract(around) - 0.5) / veins * PI) * UV.x - 0.022 * (1.0 - UV.x), UV.x - 0.86);
	color = mix(color, vein_color.rgb, fill(vein, pixel) * step(middle_size + wave, UV.x));
	if (spot_size > 0.0) {
		float side = (fract(around + 0.5) - 0.5) / veins * PI * UV.x;
		float spot = length(vec2(side, UV.x - 0.72)) - spot_size;
		color = mix(color, spot_color.rgb, fill(spot, pixel));
	}
	ALBEDO = mix(color, alarm_color.rgb, alarm * 0.55);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
