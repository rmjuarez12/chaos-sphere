shader_type canvas_item;
// Animated backdrop of the title screen: a dark planet with a glowing horizon,
// light beams and a faint grid above it, and a turning wireframe globe on rings
// below. Fills any rectangle; lengths are shares of its height.

uniform vec3 space_color : source_color = vec3(0.012, 0.03, 0.13);
uniform vec3 sky_color : source_color = vec3(0.05, 0.2, 0.68);
uniform vec3 glow_color : source_color = vec3(0.25, 0.75, 1.0);
uniform vec3 floor_color : source_color = vec3(0.03, 0.22, 0.85);
/** Height of the horizon's middle, from the top. */
uniform float horizon : hint_range(0.0, 1.0) = 0.55;
uniform float planet_radius : hint_range(0.5, 10.0) = 3.4;
uniform float globe_radius : hint_range(0.0, 1.0) = 0.36;
uniform float speed : hint_range(0.0, 3.0) = 1.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x),
		mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0)), f.x), f.y);
}

// 1 on the lines between cells, whatever the scale.
float grid_line(float x, float width) {
	float distance_to_line = abs(fract(x - 0.5) - 0.5);
	float pixel = fwidth(x);
	return 1.0 - smoothstep(width * pixel, (width + 1.0) * pixel, distance_to_line);
}

float beam(vec2 p, float angle, float offset, float width) {
	float side = p.x * cos(angle) + p.y * sin(angle) - offset;
	return exp(-side * side / (width * width));
}

float sparks(vec2 p, float scale, float time) {
	p = p * scale + vec2(0.0, time);
	vec2 cell = floor(p);
	float chance = hash(cell);
	vec2 center = vec2(hash(cell + 3.1), hash(cell + 7.7)) * 0.7 + 0.15;
	float twinkle = 0.5 + 0.5 * sin(time * 3.0 + chance * 60.0);
	return step(0.8, chance) * twinkle * exp(-length(fract(p) - center) * 26.0);
}

void fragment() {
	float aspect = dFdy(UV.y) / dFdx(UV.x);
	vec2 p = vec2((UV.x - 0.5) * aspect, UV.y);
	float time = TIME * speed;
	float height = length(p - vec2(0.0, horizon + planet_radius)) - planet_radius;

	// Above the horizon.
	vec3 sky = mix(space_color, sky_color, exp(-max(height, 0.0) * 3.2));
	float haze = noise(p * vec2(2.2, 5.0) + vec2(time * 0.05, 0.0));
	sky += sky_color * haze * 0.45 * exp(-max(height, 0.0) * 5.0);
	float beams = beam(p, 0.5, -0.45 + 0.03 * sin(time * 0.31), 0.05) + beam(p, 0.62, 0.05, 0.025)
		+ beam(p, -0.5, 0.3 + 0.03 * sin(time * 0.27), 0.05) + beam(p, -0.66, 0.05, 0.02);
	sky += glow_color * beams * 0.13;
	float panels = max(grid_line(p.x * 9.0, 0.3), grid_line(p.y * 9.0, 0.3));
	sky += glow_color * panels * 0.3 * smoothstep(0.45, 0.8, noise(p * 3.0 + time * 0.08));

	// Below it.
	float depth = clamp((UV.y - horizon) / (1.0 - horizon), 0.0, 1.0);
	vec3 ground = mix(space_color * 0.6, floor_color, smoothstep(0.1, 1.0, depth));
	vec2 flat_point = vec2(p.x, (p.y - 1.04) * 3.4);
	float ring = length(flat_point);
	float turn = atan(flat_point.y, flat_point.x) / TAU;
	float band = floor(ring * 7.0);
	float dashes = step(0.35, fract(turn * (6.0 + band * 2.0) + time * 0.02 * (mod(band, 2.0) * 2.0 - 1.0)));
	ground += glow_color * grid_line(ring * 7.0, 0.8) * (0.12 + 0.25 * dashes) * smoothstep(0.1, 0.6, depth);

	vec2 on_globe = (p - vec2(0.0, 1.1)) / globe_radius;
	float inside = 1.0 - dot(on_globe, on_globe);
	if (inside > 0.0) {
		float longitude = atan(on_globe.x, sqrt(inside)) / TAU + time * 0.01;
		float latitude = asin(clamp(on_globe.y, -1.0, 1.0)) / PI;
		float wires = max(grid_line(longitude * 24.0, 0.4), grid_line(latitude * 14.0, 0.4));
		ground += glow_color * (wires * 0.3 + 0.08);
	}
	ground += glow_color * exp(-abs(length(on_globe) - 1.0) * 40.0) * 0.35;

	vec3 color = mix(ground, sky, smoothstep(-0.002, 0.002, height));
	float edge_fade = 0.55 + 0.45 * noise(vec2(p.x * 2.0 + time * 0.06, 0.0));
	color += glow_color * exp(-abs(height) * (height > 0.0 ? 16.0 : 45.0)) * 0.6 * edge_fade;
	color += vec3(0.8, 0.95, 1.0) * exp(-abs(height) * 330.0) * edge_fade;
	color += vec3(0.6, 0.85, 1.0) * (sparks(p, 7.0, time * 0.12) + 0.6 * sparks(p + 4.0, 12.0, time * 0.2));

	vec2 from_center = UV - 0.5;
	color *= 1.0 - 0.9 * dot(from_center, from_center);
	COLOR = vec4(color, 1.0);
}
