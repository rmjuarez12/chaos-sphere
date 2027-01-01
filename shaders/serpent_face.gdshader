shader_type spatial;
// The giant serpent's skull: plain skin with its eyes painted on, like the faces of the
// characters. Both eyes are the same picture, mirrored. SerpentHead sets their mood.

#include "res://shaders/cel.gdshaderinc"
#include "res://materials/mist.gdshaderinc"

uniform vec4 skin_color : source_color = vec4(0.2, 0.74, 0.47, 1.0);
uniform vec4 socket_color : source_color = vec4(0.07, 0.47, 0.4, 1.0);
uniform vec4 lash_color : source_color = vec4(0.07, 0.05, 0.13, 1.0);
uniform vec4 white_color : source_color = vec4(1.0, 0.95, 0.72, 1.0);
uniform vec4 iris_top : source_color = vec4(0.62, 0.03, 0.1, 1.0);
uniform vec4 iris_bottom : source_color = vec4(1.0, 0.55, 0.1, 1.0);
group_uniforms eyes;
// Of the right one; the left one is its mirror image. In the skull's space.
uniform vec3 eye_place = vec3(0.64, 0.8, -0.74);
uniform vec3 eye_look = vec3(0.5, 0.2, -0.84);
uniform float eye_size = 0.62;
// Up towards the outer corner.
uniform float eye_slant : hint_range(-45.0, 45.0) = 24.0;

// 0 = shut, 1 = wide open.
instance uniform float openness : hint_range(0.0, 1.0) = 0.8;
instance uniform float pupil : hint_range(0.2, 2.0) = 1.0;
// 0 = an eye, 1 = a happy arc, 2 = squeezed shut, 3 = a spiral.
instance uniform int shape : hint_range(0, 3) = 0;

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
	float side = at.x < 0.0 ? -1.0 : 1.0;
	vec3 mirrored = vec3(side, 1.0, 1.0);
	vec3 look = normalize(eye_look);
	// x: towards its nose, y: up.
	vec3 inwards = normalize(cross(vec3(0.0, 1.0, 0.0), -look));
	inwards *= -sign(inwards.x);
	vec3 up = normalize(cross(look, inwards));
	up *= sign(up.y);
	vec3 from = (at * mirrored - eye_place) / eye_size;
	vec2 p = vec2(dot(from, inwards), dot(from, up));
	float pixel = max(length(fwidth(p)), 0.002) * 0.6;
	float is_here = step(0.15, dot(normalize(facing) * mirrored, look));
	vec3 color = lash_color.rgb;
	// What is painted there: 1 = eye, 0 = skin.
	float paint = 0.0;
	float socket = 0.0;
	if (shape == 0) {
		float slant = radians(eye_slant);
		vec2 q = vec2(p.x * cos(slant) - p.y * sin(slant), p.x * sin(slant) + p.y * cos(slant));
		// Two flat bows that meet in points at both corners; the upper one is the flatter.
		float bow = 1.0 - q.x * q.x;
		float above = 0.34 * bow * mix(-1.0, 1.0, openness) + 0.1 * q.x * bow * -1.0;
		float below = -0.5 * bow * (1.0 - 0.55 * q.x);
		above = max(above, below);
		float inside = max(q.y - above, below - q.y);
		// The lashes run on past the outer corner, to a point.
		float reach = clamp((q.x + 1.34) / 0.5, 0.0, 1.0) * clamp((1.06 - q.x) / 0.3, 0.0, 1.0);
		float outer = max(above, 0.0) + (q.x < -0.8 ? (-0.8 - q.x) * 0.3 : 0.0);
		float upper = max(q.y - outer - 0.2 * reach, min(above, outer - 0.16 * reach) - q.y);
		float lower = max(below - 0.055 * clamp(bow * 4.0, 0.0, 1.0) - q.y, q.y - above);
		socket = fill(max(q.y - outer - 0.42 * reach, below - 0.2 * bow - q.y), pixel) * fill(abs(q.x + 0.14) - 1.18, pixel);
		float white = fill(inside, pixel) * step(abs(q.x), 1.0);
		vec3 eye = mix(white_color.rgb, white_color.rgb * vec3(0.72, 0.6, 0.62), fill(above - 0.13 - q.y, pixel));
		vec2 iris = (q - vec2(0.06, -0.06)) / 0.43;
		eye = mix(eye, lash_color.rgb, fill(length(iris) - 1.0, pixel * 2.0));
		vec3 glow = mix(iris_bottom.rgb, iris_top.rgb, smoothstep(-0.8, 0.5, iris.y));
		glow = mix(glow, vec3(1.0, 0.9, 0.35), fill(length((iris - vec2(0.0, -0.6)) / vec2(0.55, 0.24)) - 1.0, pixel * 4.0) * 0.8);
		eye = mix(eye, glow, fill(length(iris) - 0.84, pixel * 2.0));
		// Upright, and as thin as a blade.
		vec2 slit = (p - vec2(0.04, -0.05)) / 0.43;
		eye = mix(eye, lash_color.rgb, fill(abs(slit.x) - 0.17 * pupil * (1.0 - slit.y * slit.y), pixel * 2.0) * step(abs(slit.y), 1.0));
		// The light comes from the same side in both.
		vec2 shine = vec2(p.x * side, p.y);
		eye = mix(eye, vec3(1.0), fill(length(shine - vec2(-0.15, 0.1)) - 0.085, pixel));
		paint = max(white, fill(min(upper, lower), pixel));
		color = mix(lash_color.rgb, eye, white);
	} else if (shape == 3) {
		float turn = atan(p.y, p.x) / 6.28318;
		float ring = abs(fract(length(p) * 3.0 - turn + TIME * 0.9) - 0.5) / 3.0;
		color = mix(vec3(1.0, 1.0, 0.95), lash_color.rgb, fill(ring - 0.055, pixel) * step(0.05, length(p)));
		color = mix(color, lash_color.rgb, fill(0.66 - length(p), pixel));
		paint = fill(length(p) - 0.76, pixel);
	} else if (shape == 1) {
		// Smug.
		float arc = abs(length(p - vec2(0.0, -0.62)) - 0.82) - 0.105 * (1.0 - p.x * p.x);
		paint = fill(max(arc, -0.16 - p.y), pixel);
	} else {
		paint = fill(min(line(p, vec2(-0.62, 0.5), vec2(0.5, 0.0)), line(p, vec2(-0.62, -0.36), vec2(0.5, 0.0))) - 0.1, pixel);
	}
	paint *= is_here;
	float mist = mist_at(VERTEX);
	// The skin takes the light, the eyes shine by themselves.
	ALBEDO = mix(skin_color.rgb, socket_color.rgb, socket * is_here) * (1.0 - paint) * (1.0 - mist);
	EMISSION = mix(color * paint, mist_color, mist);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
