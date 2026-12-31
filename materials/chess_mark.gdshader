shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_disabled;
// The next move of a chess piece: a lane with arrows from where it stands to where it
// goes, or for a leap just the square it lands on, with a frame that closes in on it.

#include "res://shaders/ornament.gdshaderinc"

uniform vec4 light_color : source_color = vec4(1.0, 0.24, 0.1, 1.0);
uniform vec4 dark_color : source_color = vec4(0.16, 0.03, 0.14, 1.0);
/// In metres. The mesh reaches from -1 to 1.
instance uniform vec2 size = vec2(3.5, 8.0);
/// How soon it moves: 0 = just come to rest, 1 = now.
instance uniform float share = 0.0;
/// How far the move is.
instance uniform float gone = 0.0;
instance uniform float is_leap = 0.0;

varying vec2 place;

void vertex() {
	place = VERTEX.xz * size * 0.5;
}

float frame(vec2 p, vec2 half_size, float line) {
	vec2 d = abs(p) - half_size;
	return abs(max(d.x, d.y) + line) - line;
}

void fragment() {
	float pixel = max(length(fwidth(place)) * 0.7, 0.0001);
	float edge = fill(frame(place, size * 0.5, 0.07), pixel);
	float light = edge;
	if (is_leap > 0.5) {
		light = max(light, fill(frame(place, size * 0.5 * mix(0.15, 1.0, share), 0.07), pixel));
		light = max(light, fill(min(abs(place.x - place.y), abs(place.x + place.y)) - 0.1, pixel) * step(length(place), 0.9));
	} else {
		// The far end is toward -Z. The square there gets a frame of its own.
		vec2 end = place + vec2(0.0, size.y * 0.5 - size.x * 0.5);
		light = max(light, fill(frame(end, vec2(size.x * 0.5), 0.07), pixel));
		light = max(light, fill(frame(end, vec2(size.x * 0.5) * mix(0.15, 1.0, share), 0.07), pixel));
		float along = place.y + abs(place.x) * -0.8 + share * 4.0;
		float arrow = abs(fract(along / 2.0) - 0.5) * 2.0 - 0.17;
		light = max(light, fill(max(arrow, abs(place.x) - 0.75), pixel) * step(size.x * 0.5, end.y) * 0.8);
	}
	ALBEDO = mix(mix(light_color.rgb, dark_color.rgb, 0.35), light_color.rgb * 1.25, light);
	ALPHA = max(light, mix(0.16, 0.5, share * share)) * (1.0 - smoothstep(0.75, 1.0, gone));
}
