shader_type spatial;
// Mountainside for a cone: rock with darker ridges, and snow that ends in a
// jagged line. On a cone, UV.y runs from 0 at the tip to 0.5 at its foot.

#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/ornament.gdshaderinc"

uniform vec4 snow_color : source_color = vec4(0.95, 0.975, 1.0, 1.0);
uniform vec4 rock_color : source_color = vec4(0.42, 0.5, 0.72, 1.0);
uniform vec4 ridge_color : source_color = vec4(0.34, 0.41, 0.63, 1.0);
/// Share of the side that lies under snow.
uniform float snow_share : hint_range(0.0, 1.0) = 0.5;

float zigzag(float x) {
	return abs(fract(x) - 0.5) * 2.0;
}

void fragment() {
	float down = UV.y * 2.0;
	float jagged = zigzag(UV.x * 14.0) * 0.16 + zigzag(UV.x * 35.0 + 0.3) * 0.07;
	float pixel = fwidth(down) * 0.7;
	float ridge = zigzag(UV.x * 21.0 + down * 0.8) - 0.32 * smoothstep(snow_share, 1.0, down);
	vec3 color = mix(rock_color.rgb, ridge_color.rgb, fill(ridge, fwidth(UV.x) * 30.0));
	color = mix(color, snow_color.rgb, fill(down - snow_share - jagged + 0.1, pixel));
	ALBEDO = color;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
