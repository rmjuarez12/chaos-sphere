shader_type spatial;
// Leaves around a snapping plant, with a rib, side veins and a dark edge that
// sets each one apart. UV.x is how far along the leaf, UV.y across it.

#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/ornament.gdshaderinc"

uniform vec4 leaf_color : source_color = vec4(0.27, 0.62, 0.3, 1.0);
uniform vec4 vein_color : source_color = vec4(0.45, 0.76, 0.34, 1.0);
uniform vec4 edge_color : source_color = vec4(0.1, 0.33, 0.24, 1.0);

void fragment() {
	float pixel = length(fwidth(UV)) * 0.7;
	float side = abs(UV.y - 0.5);
	float vein = max(abs(fract((UV.x - side * 0.35) * 7.0) - 0.5) / 7.0 - 0.012, side - 0.33);
	vec3 color = mix(leaf_color.rgb, vein_color.rgb, fill(min(vein, side - 0.035), pixel));
	color = mix(color, edge_color.rgb, fill(0.43 - side, pixel));
	ALBEDO = color;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
