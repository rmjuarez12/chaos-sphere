shader_type spatial;
// Cap of a bouncy mushroom, with pale spots.

#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/ornament.gdshaderinc"

uniform vec4 cap_color : source_color = vec4(0.92, 0.25, 0.3, 1.0);
uniform vec4 rim_color : source_color = vec4(0.74, 0.14, 0.32, 1.0);
uniform vec4 spot_color : source_color = vec4(1.0, 0.95, 0.83, 1.0);
// Mushroom sets it.
instance uniform float cap_radius = 1.5;

varying vec3 local_position;

void vertex() {
	local_position = VERTEX;
}

void fragment() {
	vec2 p = local_position.xz / cap_radius;
	float pixel = length(fwidth(p)) * 0.7;
	float out_of = length(p);
	vec3 color = mix(cap_color.rgb, rim_color.rgb, fill(0.93 - out_of, pixel));
	float turn = atan(p.y, p.x) / TAU;
	float spots = out_of - 0.2;
	// Six large ones around it, and small ones in between nearer the rim.
	float angle = (fract(turn * 6.0) - 0.5) / 6.0 * TAU;
	spots = min(spots, length(vec2(cos(angle), sin(angle)) * out_of - vec2(0.56, 0.0)) - 0.15);
	angle = (fract(turn * 6.0 + 0.5) - 0.5) / 6.0 * TAU;
	spots = min(spots, length(vec2(cos(angle), sin(angle)) * out_of - vec2(0.8, 0.0)) - 0.075);
	ALBEDO = mix(color, spot_color.rgb, fill(spots, pixel));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
