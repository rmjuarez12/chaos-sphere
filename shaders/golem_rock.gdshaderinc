// The magma golem's rock: big dark plates with magma in the cracks between them, all around
// it and without a seam.

uniform vec4 stone_color : source_color = vec4(0.25, 0.24, 0.34, 1.0);
uniform vec4 shade_color : source_color = vec4(0.18, 0.17, 0.27, 1.0);
uniform vec4 glow_color : source_color = vec4(1.0, 0.42, 0.06, 1.0);
uniform vec4 hot_color : source_color = vec4(1.0, 0.8, 0.28, 1.0);
uniform float plate_size : hint_range(0.2, 8.0) = 2.5;
// 0 = calm, 1 = about to strike, or hurt.
instance uniform float heat : hint_range(0.0, 1.0) = 0.0;

vec3 random_place(ivec3 cell) {
	uvec3 n = uvec3(cell + 32768) * 1664525u + 1013904223u;
	n.x += n.y * n.z;
	n.y += n.z * n.x;
	n.z += n.x * n.y;
	n ^= n >> uvec3(16u);
	n.x += n.y * n.z;
	n.y += n.z * n.x;
	n.z += n.x * n.y;
	return vec3(n & uvec3(65535u)) / 65536.0;
}

void paint_rock(vec3 place, out vec3 color, out vec3 glow) {
	vec3 p = place / plate_size + 11.3;
	float pixel = length(fwidth(p)) * 0.6;
	ivec3 cell = ivec3(floor(p));
	vec3 f = fract(p);
	float best = 9.0;
	float second = 9.0;
	vec3 to_best = vec3(0.0);
	vec3 to_second = vec3(1.0);
	float pick = 0.0;
	for (int i = 0; i < 27; i++) {
		ivec3 at = ivec3(i % 3, (i / 3) % 3, i / 9) - 1;
		vec3 spot = random_place(cell + at);
		vec3 to = vec3(at) + spot - f;
		float away = dot(to, to);
		if (away < best) {
			second = best;
			to_second = to_best;
			best = away;
			to_best = to;
			pick = spot.x;
		} else if (away < second) {
			second = away;
			to_second = to;
		}
	}
	float edge = dot(0.5 * (to_best + to_second), normalize(to_second - to_best));
	float width = 0.03 + 0.022 * heat;
	float crack = 1.0 - smoothstep(width - pixel, width + pixel, edge);
	// A dark rim makes the plates look thick.
	float rim = 1.0 - smoothstep(width + 0.035 - pixel, width + 0.035 + pixel, edge);
	color = mix(mix(stone_color.rgb, shade_color.rgb, step(0.5, pick)), shade_color.rgb * 0.45, rim) * (1.0 - crack);
	float core = 1.0 - smoothstep(width * 0.45 - pixel, width * 0.45 + pixel, edge);
	glow = mix(glow_color.rgb * 0.85, hot_color.rgb, max(heat * 0.7, core * 0.6)) * crack;
}
