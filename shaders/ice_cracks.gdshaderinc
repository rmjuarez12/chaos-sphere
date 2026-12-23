// The pattern of cracks in ice, shared by the ice floors.

// Two random numbers for a cell. In whole numbers: with fract(sin()), rounding
// differs from pixel to pixel and the cracks get speckled.
vec2 hash2(vec2 cell) {
	uvec2 n = uvec2(ivec2(round(cell)) + 32768);
	n = n * 1664525u + 1013904223u;
	n.x += n.y * 1664525u;
	n.y += n.x * 1664525u;
	n ^= n >> uvec2(16u);
	n.x += n.y * 1664525u;
	n.y += n.x * 1664525u;
	n ^= n >> uvec2(16u);
	return vec2(n & uvec2(65535u)) / 65536.0;
}

// x: distance to the nearest crack. y: a random number for the piece.
vec2 pieces(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	vec2 nearest = vec2(0.0);
	vec2 nearest_cell = vec2(0.0);
	float best = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 at = vec2(float(x), float(y));
			vec2 to = at + hash2(cell + at) - f;
			float away = dot(to, to);
			if (away < best) {
				best = away;
				nearest = to;
				nearest_cell = at;
			}
		}
	}
	float edge = 8.0;
	for (int y = -2; y <= 2; y++) {
		for (int x = -2; x <= 2; x++) {
			vec2 at = nearest_cell + vec2(float(x), float(y));
			vec2 to = at + hash2(cell + at) - f;
			vec2 between = to - nearest;
			if (dot(between, between) > 0.0001) {
				edge = min(edge, dot(0.5 * (nearest + to), normalize(between)));
			}
		}
	}
	return vec2(edge, hash2(cell + nearest_cell + 5.0).x);
}
