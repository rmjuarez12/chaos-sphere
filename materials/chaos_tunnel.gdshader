shader_type spatial;
// The way into the Chaos Ball, seen from the inside: bands that wind around the tube and
// rush by, darker and darker, toward a light at the far end (+Y of the mesh).
render_mode unshaded, cull_front;

#include "res://shaders/ornament.gdshaderinc"

uniform vec4 dark_color : source_color = vec4(0.09, 0.03, 0.22, 1.0);
uniform vec4 band_color : source_color = vec4(0.3, 0.1, 0.62, 1.0);
uniform vec4 bright_color : source_color = vec4(0.72, 0.42, 1.0, 1.0);
uniform vec4 light_color : source_color = vec4(1.0, 0.95, 1.0, 1.0);
uniform float arms : hint_range(1.0, 12.0, 1.0) = 4.0;
// Turns per metre.
uniform float twist = 0.09;
// How far from the middle of the tube.
uniform float light_from = -20.0;
uniform float light_to = 45.0;
// In seconds; the scene sets it.
uniform float time = 0.0;

varying vec3 local_position;

void vertex() {
	local_position = VERTEX;
}

void fragment() {
	float around = atan(local_position.z, local_position.x) / 6.2831853;
	float along = -local_position.y;
	float wave = 0.05 * sin(along * 0.6 + around * 12.566);
	// Not fwidth(lane): it jumps where the angle starts over.
	float pixel = arms * twist * length(fwidth(local_position)) * 1.2;
	float lane = abs(fract(around * arms + along * twist * arms + time * 1.1 + wave) - 0.5);
	vec3 color = mix(dark_color.rgb, band_color.rgb, fill(lane - 0.24, pixel));
	color = mix(color, bright_color.rgb, fill(lane - 0.055, pixel));
	color = mix(color, light_color.rgb, smoothstep(light_from, light_to, -along));
	ALBEDO = color;
}
