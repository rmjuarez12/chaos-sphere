shader_type spatial;
// Clock of a pressure plate: a ring of light that drains, around the Warden's eye.

#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/ornament.gdshaderinc"

uniform vec4 light_color : source_color = vec4(1.0, 0.74, 0.2, 1.0);
uniform vec4 stone_color : source_color = vec4(0.2, 0.17, 0.3, 1.0);
uniform vec4 rim_color : source_color = vec4(0.1, 0.08, 0.17, 1.0);
uniform float radius = 1.5;
/// How much time is left. 0 = not pressed.
instance uniform float share = 0.0;

varying vec3 place;
varying float is_top;

void vertex() {
	place = VERTEX;
	is_top = step(0.5, NORMAL.y);
}

void fragment() {
	vec2 p = place.xz / radius;
	float pixel = max(length(fwidth(p)) * 0.7, 0.0001);
	float r = length(p);
	// Runs out clockwise, from the far side.
	float turn = fract(atan(p.x, -p.y) / TAU + 1.0);
	float ring = max(r - 0.92, 0.7 - r);
	float eye = max(length(vec2(abs(p.x), abs(p.y) + 0.42)) - 0.66, 0.15 - r);
	float is_lit = share > 0.0 ? 1.0 : 0.0;
	float left = share >= 0.999 ? 1.0 : 1.0 - step(share, turn);
	vec3 dim = mix(stone_color.rgb, light_color.rgb, 0.5);
	vec3 color = stone_color.rgb;
	color = mix(color, rim_color.rgb, fill(0.96 - r, pixel));
	float on_ring = fill(ring, pixel) * is_top;
	float on_eye = fill(eye, pixel) * is_top;
	color = mix(color, mix(dim, mix(rim_color.rgb, light_color.rgb, left), is_lit), on_ring);
	color = mix(color, mix(light_color.rgb * 0.9, light_color.rgb, is_lit), on_eye);
	ALBEDO = color;
	EMISSION = light_color.rgb * (on_ring * left * is_lit * 0.8 + on_eye * mix(0.25, 0.9, is_lit));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
