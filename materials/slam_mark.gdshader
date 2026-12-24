shader_type spatial;
render_mode unshaded, shadows_disabled;
// Where the golem is going to strike: its arm and its fist, drawn on the arena's
// floor. The mark fills up from the fist's middle until the blow lands.

uniform vec4 color : source_color = vec4(1.0, 0.16, 0.08, 1.0);
uniform vec4 filled_color : source_color = vec4(1.0, 0.72, 0.15, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float strip_half_width = 2.2;
uniform float fist_at = 15.6;
uniform float fist_radius = 3.3;
// The mark ends with the floor.
uniform vec2 arena_centre = vec2(0.0, 12.4);
uniform float arena_radius = 9.2;

varying vec2 place;

void vertex() {
	place = VERTEX.xz;
}

void fragment() {
	float from_fist = length(place - vec2(0.0, fist_at));
	float inside = from_fist - fist_radius;
	if (place.y < fist_at) {
		inside = min(inside, abs(place.x) - strip_half_width);
	}
	if (inside > 0.0 || length(place - arena_centre) > arena_radius) {
		discard;
	}
	bool is_border = inside > -0.16;
	bool is_filled = from_fist < progress * (fist_at - 2.0);
	bool is_stripe = fract((place.x + place.y) * 0.45) < 0.5;
	// Blinks faster and faster.
	float blink = step(0.5, fract(progress * progress * 7.0));
	ALBEDO = is_border ? filled_color.rgb : mix(color.rgb, filled_color.rgb, is_filled ? 0.55 + 0.35 * blink : 0.0);
	ALPHA = is_border ? 1.0 : (is_filled ? 0.8 : (is_stripe ? 0.62 : 0.4));
}
