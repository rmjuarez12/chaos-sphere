shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// A wall of magma, or of anything else, that runs outward over a round floor, with gaps in it.
// The mesh only carries UVs: x = around, y = from its front (0) to its tail (1).

uniform float radius = 1.0;
uniform float width = 1.6;
uniform float height = 1.3;
// Where the gaps are (radians), and half of how wide each is.
uniform vec3 gaps = vec3(0.0);
uniform float gap_half = 0.4;
// Of the floor it runs on, as seen from where the wave started.
uniform vec2 floor_middle = vec2(0.0);
uniform float floor_radius = 9.0;
// The same toward +X and -X, where the edge may have broken off.
uniform float side_radius = 9.0;
// 1 = as high as it gets.
uniform float strength = 1.0;
// From its foot to its crest.
uniform vec3 color_foot = vec3(0.62, 0.07, 0.03);
uniform vec3 color_low = vec3(0.96, 0.3, 0.05);
uniform vec3 color_high = vec3(1.0, 0.62, 0.12);
uniform vec3 color_crest = vec3(1.0, 0.93, 0.5);

varying float v_rise;
varying float v_profile;

float away(float a, float b) {
	return abs(mod(a - b + PI, TAU) - PI);
}

void vertex() {
	float around = UV.x * TAU;
	vec2 dir = vec2(sin(around), cos(around));
	float from_gap = min(away(around, gaps.x), min(away(around, gaps.y), away(around, gaps.z)));
	float open = smoothstep(gap_half, gap_half + 0.14, from_gap);
	vec2 at = dir * max(radius + (0.3 - UV.y) * width, 0.0);
	vec2 from_middle = at - floor_middle;
	float reach = abs(from_middle.y) < abs(from_middle.x) * 1.19 ? side_radius : floor_radius;
	float inside = 1.0 - smoothstep(reach - 0.5, reach, length(from_middle));
	float crest = sin(pow(UV.y, 0.7) * PI);
	float wobble = 1.0 + 0.16 * sin(around * 17.0 + TIME * 11.0) + 0.1 * sin(around * 31.0 - TIME * 17.0);
	v_rise = crest * open * inside * strength;
	v_profile = UV.y;
	// It curls over, outward.
	at += dir * crest * 0.35 * strength;
	VERTEX = vec3(at.x, 0.02 + v_rise * height * wobble, at.y);
}

void fragment() {
	if (v_rise < 0.04) {
		discard;
	}
	float hot = v_rise;
	vec3 color = mix(color_foot, color_low, step(0.25, hot));
	color = mix(color, color_high, step(0.55, hot));
	color = mix(color, color_crest, step(0.86, hot));
	ALBEDO = color;
}
