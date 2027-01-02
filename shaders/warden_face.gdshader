shader_type spatial;
// Nobody is inside of the Warden's helmet: only darkness, and two eyes that burn in it.
// Both are the same picture, mirrored. WardenBody sets their mood.

#include "res://shaders/cel.gdshaderinc"

uniform vec4 dark_color : source_color = vec4(0.05, 0.03, 0.1, 1.0);
uniform vec4 eye_top : source_color = vec4(0.62, 0.22, 1.0, 1.0);
uniform vec4 eye_bottom : source_color = vec4(1.0, 0.72, 1.0, 1.0);
uniform vec4 rage_top : source_color = vec4(1.0, 0.1, 0.32, 1.0);
uniform vec4 rage_bottom : source_color = vec4(1.0, 0.8, 0.42, 1.0);
// Of the one at +X, in the head's space.
uniform vec2 eye_place = vec2(0.64, 1.2);
uniform float eye_size = 0.51;

// 0 = an eye, 1 = squeezed shut, 2 = a spiral, 3 = wide open, round and trembling.
instance uniform int shape : hint_range(0, 3) = 0;
instance uniform float openness : hint_range(0.0, 1.2) = 0.8;
// How far the upper edge comes down toward the nose; less than 0 = worried.
instance uniform float anger : hint_range(-1.0, 1.0) = 0.6;
instance uniform float pupil : hint_range(0.0, 2.0) = 1.0;
// How far the lower edge comes up, as if it smiled.
instance uniform float smile : hint_range(0.0, 1.0) = 0.0;
// 0 = nobody is there.
instance uniform float fire : hint_range(0.0, 1.0) = 1.0;
// From violet to red.
instance uniform float rage : hint_range(0.0, 1.0) = 0.0;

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
	vec3 color = dark_color.rgb;
	vec3 glow = vec3(0.0);
	if (facing.z > 0.1) {
		float side = at.x < 0.0 ? -1.0 : 1.0;
		// x: toward its nose, y: up.
		vec2 p = vec2(eye_place.x - at.x * side, at.y - eye_place.y) / eye_size;
		float pixel = max(length(fwidth(p)), 0.002) * 0.6;
		vec3 light = mix(mix(eye_bottom.rgb, eye_top.rgb, smoothstep(-0.5, 0.6, p.y)), mix(rage_bottom.rgb, rage_top.rgb, smoothstep(-0.5, 0.6, p.y)), rage);
		float lit = 0.0;
		float halo = length(p);
		if (shape == 0) {
			// Flat bows that meet in points, the outer one high up.
			float bow = 1.0 - p.x * p.x;
			float tilt = -0.28 * anger * p.x;
			float top = min(0.95 * bow + tilt, mix(-0.55, 0.95, openness) - anger * 0.6 * (p.x + 0.1));
			float bottom = mix(-0.8 * bow * (1.0 - 0.2 * p.x) + tilt, -0.2 * bow + 0.05, smile);
			float inside = max(max(p.y - top, bottom - p.y), abs(p.x) - 1.0);
			lit = fill(inside, pixel);
			halo = max(inside, 0.0) + 0.5;
			vec2 slit = (p - vec2(0.12, -0.02)) / vec2(0.15, 0.48) / max(pupil, 0.01);
			lit *= 1.0 - fill(length(slit) - 1.0, pixel * 4.0) * step(0.05, pupil);
		} else if (shape == 1) {
			float gap = min(line(p, vec2(-0.75, 0.55), vec2(0.55, 0.0)), line(p, vec2(-0.75, -0.55), vec2(0.55, 0.0)));
			lit = fill(gap - 0.14, pixel);
			halo = gap + 0.5;
		} else if (shape == 2) {
			float turn = atan(p.y, p.x) / 6.28318;
			float ring = abs(fract(length(p) * 2.3 - turn + TIME * 1.1) - 0.5) / 2.3;
			lit = fill(0.1 - ring, pixel) * fill(length(p) - 0.92, pixel);
		} else {
			p += 0.03 * vec2(sin(TIME * 47.0), sin(TIME * 61.0));
			lit = fill(length(p / vec2(0.82, 1.0)) - 1.0, pixel);
			lit *= 1.0 - fill(length(p - vec2(0.1, 0.0)) - 0.24 * pupil, pixel);
		}
		// Its light on the inside of the helmet.
		glow = light * 0.22 * (1.0 - smoothstep(0.45, 1.25, halo)) * (1.0 - lit) * fire;
		color *= 1.0 - lit;
		glow += light * lit * fire;
	}
	ALBEDO = color;
	EMISSION = glow;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
