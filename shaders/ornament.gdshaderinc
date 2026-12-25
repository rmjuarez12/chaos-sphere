// Drawing shapes on the stage's surfaces. Each shape is a signed distance
// (negative inside); fill() turns it into a hard edge with one soft pixel.

// `pixel` is the size of a screen pixel in the shape's units. Pass it in rather
// than using fwidth(shape), which breaks along the seams of repeating patterns.
float fill(float shape, float pixel) {
	return clamp(0.5 - shape / max(pixel, 0.00001), 0.0, 1.0);
}

float compass_star(vec2 p, float size) {
	vec2 a = abs(p);
	float longer = min(a.x + a.y * 3.5, a.y + a.x * 3.5) - size;
	vec2 d = abs(vec2(p.x + p.y, p.x - p.y)) * 0.7071;
	float shorter = min(d.x + d.y * 3.5, d.y + d.x * 3.5) - size * 0.62;
	return min(longer, shorter) / 3.64;
}

float gear(vec2 p, float size) {
	float r = length(p);
	float teeth = clamp(cos(atan(p.y, p.x) * 8.0) * 3.0, -1.0, 1.0);
	float ring = max(r - size * (0.88 + 0.12 * teeth), size * 0.5 - r);
	return min(ring, r - size * 0.22);
}

float rose_window(vec2 p, float size) {
	float r = length(p);
	float petals = max(r - size * (0.72 + 0.28 * abs(cos(atan(p.y, p.x) * 4.0))), size * 0.36 - r);
	float ribs = size * 0.05 - abs(sin(atan(p.y, p.x) * 4.0)) * r * 0.25;
	return min(max(petals, ribs), r - size * 0.24);
}

float gothic_cross(vec2 p, float size) {
	vec2 a = abs(p);
	float along = max(a.x, a.y);
	float across = min(a.x, a.y);
	return max(across - size * (0.1 + 0.4 * pow(along / size, 2.0)), along - size);
}

// Magic circle: two rings, ticks between them, and an eye in the middle.
float magic_circle(vec2 p, float size) {
	float line = size * 0.055;
	float r = length(p);
	float rings = min(abs(r - size * 0.93), abs(r - size * 0.62)) - line;
	float tick = abs(fract(atan(p.y, p.x) / TAU * 12.0) - 0.5) * TAU / 12.0 * r - line;
	tick = max(tick, max(size * 0.62 - r, r - size * 0.93));
	vec2 a = abs(p);
	float eye = max(length(vec2(a.x, a.y + size * 0.36)) - size * 0.6, size * 0.14 - r);
	return min(min(rings, tick), min(eye, r - size * 0.08));
}

// Six arms with a pair of twigs each.
float snowflake(vec2 p, float size) {
	float line = size * 0.075;
	float turn = TAU / 6.0;
	float angle = mod(atan(p.y, p.x) + turn * 0.5, turn) - turn * 0.5;
	vec2 arm = length(p) * vec2(cos(angle), abs(sin(angle)));
	float shape = max(arm.y - line, arm.x - size);
	for (float at = 0.4; at < 0.8; at += 0.3) {
		vec2 twig = arm - vec2(size * at, 0.0);
		vec2 q = vec2(twig.x * 0.5 + twig.y * 0.866, abs(twig.x * 0.866 - twig.y * 0.5));
		shape = min(shape, max(q.y - line * 0.85, max(q.x - size * 0.3, -q.x)));
	}
	return shape;
}

// A drop of fire with a hollow heart, its tip toward -y.
float flame_drop(vec2 p, float size) {
	p /= size;
	p.x += 0.16 * sin(p.y * 4.0) * smoothstep(0.3, -1.0, p.y);
	float up = clamp((0.95 - p.y) / 1.95, 0.0, 1.0);
	float wide = 0.72 * sqrt(up) * pow(1.0 - up, 0.75) * 1.75;
	float outer = abs(p.x) - wide;
	outer = max(outer, max(p.y - 0.95, -1.0 - p.y));
	float heart = length(vec2(p.x * 1.3, p.y - 0.42)) - 0.3;
	return max(outer, -heart) * size * 0.7;
}

// A leaf on a short stalk, with a hollow midrib and veins. Its tip is toward -y.
float jungle_leaf(vec2 p, float size) {
	p /= size;
	float up = clamp((0.62 - p.y) / 1.62, 0.0, 1.0);
	float wide = 0.62 * pow(sin(PI * pow(up, 0.75)), 0.8);
	float blade = max(abs(p.x) - wide, max(p.y - 0.62, -1.0 - p.y));
	float rib = max(abs(p.x) - 0.05, -0.72 - p.y);
	float vein = abs(fract((p.y + abs(p.x) * 0.9) * 2.4 + 0.2) - 0.5) / 2.4 - 0.035;
	blade = max(blade, -min(rib, max(vein, abs(p.x) - 0.42)));
	float stalk = max(abs(p.x) - 0.07, max(p.y - 1.0, 0.5 - p.y));
	return min(blade, stalk) * size * 0.7;
}

// 0 compass star, 1 gear, 2 rose window, 3 gothic cross, 4 magic circle, 5 snowflake, 6 flame, 7 leaf
float motif_shape(int motif, vec2 p, float size) {
	if (motif == 1) return gear(p, size);
	if (motif == 2) return rose_window(p, size);
	if (motif == 3) return gothic_cross(p, size);
	if (motif == 4) return magic_circle(p, size);
	if (motif == 5) return snowflake(p, size);
	if (motif == 6) return flame_drop(p, size);
	if (motif == 7) return jungle_leaf(p, size);
	return compass_star(p, size);
}

// Window with a pointed top. p.y runs up from where the point starts to close.
float pointed_arch(vec2 p, float half_width, float below) {
	float x = abs(p.x);
	float arc = length(vec2(x + half_width * 0.7, max(p.y, 0.0))) - half_width * 1.7;
	return max(arc, -p.y - below);
}
