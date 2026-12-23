shader_type spatial;
// Clockwork disc for turning platforms: brass wedges around a big gear, with a
// riveted rim. The wedges show how fast it turns.

#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/ornament.gdshaderinc"

uniform vec4 plate_color_a : source_color = vec4(1.0, 0.84, 0.55, 1.0);
uniform vec4 plate_color_b : source_color = vec4(0.94, 0.6, 0.24, 1.0);
uniform vec4 accent_color : source_color = vec4(0.62, 0.31, 0.12, 1.0);
uniform vec4 rim_color : source_color = vec4(0.36, 0.25, 0.27, 1.0);
uniform float wedges : hint_range(4.0, 32.0, 2.0) = 16.0;
uniform float radius : hint_range(0.5, 20.0) = 4.0;

varying vec3 local_position;
varying vec3 local_normal;

void vertex() {
	local_position = VERTEX;
	local_normal = NORMAL;
}

void fragment() {
	vec2 p = local_position.xz;
	vec3 color = rim_color.rgb;
	if (local_normal.y > 0.5) {
		float pixel = length(fwidth(p)) * 0.7;
		float r = length(p);
		float cell = TAU / wedges;
		float angle = atan(p.y, p.x) + PI;
		float index = floor(angle / cell);
		float from_joint = (0.5 - abs(fract(angle / cell) - 0.5)) * cell * r;
		// Two rings of wedges, the inner one shifted by one.
		float ring = step(r, radius * 0.68);
		color = mod(index + ring, 2.0) < 0.5 ? plate_color_a.rgb : plate_color_b.rgb;
		color = mix(color, accent_color.rgb, fill(from_joint - 0.02, pixel));
		color = mix(color, accent_color.rgb, fill(abs(r - radius * 0.68) - 0.04, pixel));
		color = mix(color, plate_color_a.rgb, fill(r - radius * 0.44, pixel));
		color = mix(color, accent_color.rgb, fill(gear(p, radius * 0.4), pixel));
		color = mix(color, rim_color.rgb, fill(radius * 0.93 - r, pixel));
		float bolt_angle = (fract(angle / cell) - 0.5) * cell;
		vec2 bolt = vec2(bolt_angle * r, r - radius * 0.965);
		color = mix(color, plate_color_a.rgb, fill(length(bolt) - 0.06, pixel));
	}
	ALBEDO = color;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
