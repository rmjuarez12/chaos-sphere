shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_disabled;
// Where a cannonball will land: a shadow that grows, inside a ring that marks how far
// the blast reaches, and a second ring that closes in on it until the moment it hits.

#include "res://shaders/ornament.gdshaderinc"

uniform vec4 light_color : source_color = vec4(1.0, 0.24, 0.1, 1.0);
uniform vec4 dark_color : source_color = vec4(0.09, 0.03, 0.12, 1.0);
/// The mesh is this much larger than the blast.
uniform float reach = 1.7;
/// 0 = just fired, 1 = it lands.
instance uniform float share = 0.0;

varying vec2 place;

void vertex() {
	place = VERTEX.xz * 2.0 * reach;
}

void fragment() {
	float r = length(place);
	float pixel = max(fwidth(r), 0.0001);
	float edge = fill(abs(r - 0.95) - 0.05, pixel);
	float closing = mix(1.65, 0.95, share);
	float ring = fill(abs(r - closing) - 0.04, pixel);
	float shadow = fill(r - mix(0.12, 0.42, share), pixel);
	float inside = fill(r - 0.95, pixel);
	// Four notches, so that it reads as a target and not as something to collect.
	float notch = fill(min(abs(place.x), abs(place.y)) - 0.05, pixel) * step(0.62, r) * inside;
	float light = max(max(edge, ring), notch);
	ALBEDO = mix(mix(light_color.rgb, dark_color.rgb, shadow), light_color.rgb * 1.25, light);
	ALPHA = max(max(light, shadow * 0.8), inside * mix(0.18, 0.5, share * share));
}
