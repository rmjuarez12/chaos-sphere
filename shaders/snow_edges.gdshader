shader_type canvas_item;
// Snow that closes in from the edges of the screen. amount: 0 = none, 1 = the
// avalanche is right behind, 1.6 = buried.
uniform float amount : hint_range(0.0, 1.6) = 0.0;
uniform vec4 color : source_color = vec4(0.97, 0.99, 1.0, 1.0);
uniform vec4 shade_color : source_color = vec4(0.55, 0.75, 0.95, 1.0);

// Round puffs along a line, 0 to 1 high.
float puffs(float x, float seed) {
	float cell = floor(x);
	float away = fract(x) - 0.5;
	float size = 0.6 + 0.4 * fract(sin(cell * 12.9 + seed) * 43758.5);
	return sqrt(max(0.3 - away * away, 0.0)) * 1.8 * size;
}

void fragment() {
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 at = vec2(UV.x * aspect, UV.y);
	float side = min(at.x, aspect - at.x);
	float left = step(at.x, aspect * 0.5);
	float sides = puffs(at.y * 6.0 + TIME * 1.3 + left * 3.7, left) * 0.09;
	float below = puffs(at.x * 6.0 + TIME * 0.4, 5.0) * 0.07;
	// How deep into the snow this pixel is.
	float reach = amount * amount * 0.24 + max(amount - 1.0, 0.0) * 2.0;
	float grown = smoothstep(0.0, 0.25, amount);
	float depth = max(reach + (sides - 0.05) * grown - side, reach * 0.55 + (below - 0.05) * grown - (1.0 - at.y));
	float pixel = SCREEN_PIXEL_SIZE.y * 1.5;
	float inside = clamp(depth / pixel, 0.0, 1.0);
	COLOR = vec4(mix(shade_color.rgb, color.rgb, clamp((depth - 0.018) / pixel, 0.0, 1.0)), inside * step(0.001, amount));
}
