shader_type spatial;
// Round stone with a carved band around it and some moss. The pattern sticks to
// the stone, so that you can see it roll.

#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/ornament.gdshaderinc"

uniform vec4 stone_color : source_color = vec4(0.66, 0.6, 0.5, 1.0);
uniform vec4 band_color : source_color = vec4(0.84, 0.72, 0.48, 1.0);
uniform vec4 line_color : source_color = vec4(0.32, 0.27, 0.26, 1.0);
uniform vec4 moss_color : source_color = vec4(0.42, 0.62, 0.3, 1.0);

varying vec3 direction;

void vertex() {
	direction = normalize(VERTEX);
}

void fragment() {
	// Around the axis it rolls about (X), and along it.
	float across = direction.x;
	float around = atan(direction.y, direction.z) / TAU;
	float pixel = length(fwidth(direction)) * 0.7;
	float spots = sin(direction.y * 5.0 + sin(direction.z * 4.0)) * sin(direction.z * 5.5 + direction.x * 4.0);
	vec3 color = mix(stone_color.rgb, moss_color.rgb, fill(0.55 - spots, pixel * 4.0));
	float zigzag = abs(fract(around * 12.0) - 0.5) * 0.56 - 0.14;
	color = mix(color, band_color.rgb, fill(abs(across) - 0.3, pixel));
	color = mix(color, line_color.rgb, fill(abs(across - zigzag) - 0.035, pixel));
	color = mix(color, line_color.rgb, fill(abs(abs(across) - 0.3) - 0.03, pixel));
	color = mix(color, line_color.rgb, fill(abs(abs(across) - 0.78) - 0.03, pixel));
	ALBEDO = color;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
