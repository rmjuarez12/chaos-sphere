shader_type spatial;
// The magma golem's skull: its rock, with two holes in it where the fire inside looks out.
// Both eyes are the same picture, mirrored. LavaGolem sets their mood.

#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/golem_rock.gdshaderinc"

uniform vec4 socket_color : source_color = vec4(0.06, 0.03, 0.07, 1.0);
uniform vec4 eye_top : source_color = vec4(1.0, 0.45, 0.05, 1.0);
uniform vec4 eye_bottom : source_color = vec4(1.0, 0.93, 0.45, 1.0);
// Of the one at +X, in the skull's space.
uniform vec2 eye_place = vec2(1.32, 3.05);
uniform float eye_size = 1.2;

// 0 = an eye, 1 = squeezed shut, 2 = a spiral.
instance uniform int shape : hint_range(0, 2) = 0;
instance uniform float openness : hint_range(0.0, 1.2) = 0.8;
// How far the upper edge comes down toward the nose; less than 0 = worried.
instance uniform float anger : hint_range(-1.0, 1.0) = 0.6;
instance uniform float pupil : hint_range(0.0, 2.0) = 1.0;
// 0 = the fire is out.
instance uniform float fire : hint_range(0.0, 1.0) = 1.0;

varying vec3 at;
varying vec3 facing;

void vertex() {
	at = VERTEX;
	facing = NORMAL;
}

float fill(float distance_to, float pixel) {
	return 1.0 - smoothstep(-pixel, pixel, distance_to);
}

float line(vec2 p, vec2 a, vec2 b) {
	vec2 along = b - a;
	return length(p - a - along * clamp(dot(p - a, along) / dot(along, along), 0.0, 1.0));
}

void fragment() {
	vec3 color;
	vec3 glow;
	paint_rock(at, color, glow);
	if (facing.z > 0.1) {
		float side = at.x < 0.0 ? -1.0 : 1.0;
		// x: toward its nose, y: up.
		vec2 p = vec2(eye_place.x - at.x * side, at.y - eye_place.y) / eye_size;
		float pixel = max(length(fwidth(p)), 0.002) * 0.6;
		vec3 light = mix(eye_bottom.rgb, eye_top.rgb, smoothstep(-0.5, 0.6, p.y + 0.15 * p.x));
		float dark = 0.0;
		float lit = 0.0;
		if (shape == 0) {
			// Flat bows that meet in points, the outer one high up.
			float bow = 1.0 - p.x * p.x;
			float tilt = -0.3 * anger * p.x;
			float top = min(0.72 * bow + tilt, mix(-0.55, 0.62, openness) - anger * 0.62 * (p.x + 0.1));
			float bottom = -0.56 * bow * (1.0 - 0.3 * p.x) + tilt;
			float inside = max(max(p.y - top, bottom - p.y), abs(p.x) - 1.0);
			lit = fill(inside, pixel);
			dark = fill(inside - 0.17, pixel);
			vec2 slit = (p - vec2(0.14, -0.14)) / vec2(0.115, 0.36) / max(pupil, 0.01);
			lit *= 1.0 - fill(length(slit) - 1.0, pixel * 4.0) * step(0.05, pupil);
		} else if (shape == 1) {
			float gap = min(line(p, vec2(-0.7, 0.45), vec2(0.5, 0.0)), line(p, vec2(-0.7, -0.45), vec2(0.5, 0.0)));
			lit = fill(gap - 0.11, pixel);
			dark = fill(gap - 0.26, pixel);
		} else {
			float turn = atan(p.y, p.x) / 6.28318;
			float ring = abs(fract(length(p) * 2.6 - turn + TIME * 0.9) - 0.5) / 2.6;
			dark = fill(length(p) - 0.82, pixel);
			lit = fill(0.085 - ring, pixel) * fill(length(p) - 0.7, pixel);
		}
		color = mix(color, socket_color.rgb, dark) * (1.0 - lit);
		glow = mix(glow * (1.0 - dark), mix(light, vec3(1.0, 0.95, 0.7), heat * 0.4) * mix(0.12, 1.0, fire), lit);
	}
	ALBEDO = color;
	EMISSION = glow;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
