shader_type spatial;
// Face of a clock, on the top of a flat cylinder: twelve marks and two hands that
// go round much faster than a real clock's. The top of the dial is toward -Z.

#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/ornament.gdshaderinc"

uniform vec4 face_color : source_color = vec4(1.0, 0.96, 0.84, 1.0);
uniform vec4 ring_color : source_color = vec4(0.93, 0.66, 0.27, 1.0);
uniform vec4 mark_color : source_color = vec4(0.24, 0.27, 0.45, 1.0);
uniform vec4 gear_color : source_color = vec4(0.97, 0.86, 0.6, 1.0);
// Seconds it takes the long hand to go round once.
uniform float round_time : hint_range(1.0, 600.0) = 60.0;
// Off for a dial with something else as its hands.
uniform bool has_hands = true;

varying vec2 dial;
varying float is_front;

void vertex() {
	// 1 at the rim, whatever its size.
	dial = vec2(VERTEX.x, -VERTEX.z) / max(length(VERTEX.xz), 0.0001) * step(0.0001, length(VERTEX.xz));
	is_front = step(0.5, NORMAL.y);
}

// A hand that points this far round (0 to 1), clockwise.
float hand(vec2 p, float turn, float reach, float width) {
	float angle = turn * TAU;
	vec2 way = vec2(sin(angle), cos(angle));
	float along = dot(p, way);
	float across = abs(dot(p, vec2(way.y, -way.x)));
	return max(across - width * (1.0 - 0.6 * clamp(along / reach, 0.0, 1.0)), max(along - reach, -along - 0.12));
}

void fragment() {
	vec3 color = ring_color.rgb;
	float glow = 0.0;
	if (is_front > 0.5) {
		vec2 p = dial;
		float r = length(p);
		float pixel = length(fwidth(p)) * 0.7;
		color = mix(ring_color.rgb, face_color.rgb, fill(r - 0.88, pixel));
		glow = fill(r - 0.88, pixel) * 0.25;
		color = mix(color, gear_color.rgb, fill(gear(p, 0.45), pixel));
		float turn = atan(p.x, p.y) / TAU;
		float hour = abs(fract(turn * 12.0 + 0.5) - 0.5) / 12.0 * TAU * r;
		float quarter = abs(fract(turn * 4.0 + 0.5) - 0.5) / 4.0 * TAU * r;
		color = mix(color, mark_color.rgb, fill(max(hour - 0.02, abs(r - 0.76) - 0.07), pixel));
		color = mix(color, mark_color.rgb, fill(max(quarter - 0.045, abs(r - 0.74) - 0.1), pixel));
		if (has_hands) {
			// It ticks: 60 small jumps for every round.
			float now = floor(TIME / round_time * 60.0) / 60.0;
			color = mix(color, mark_color.rgb, fill(hand(p, 0.83 + now / 12.0, 0.45, 0.06), pixel));
			color = mix(color, mark_color.rgb, fill(hand(p, now, 0.68, 0.045), pixel));
		}
		color = mix(color, ring_color.rgb, fill(r - 0.07, pixel));
	}
	ALBEDO = color;
	EMISSION = color * glow;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
