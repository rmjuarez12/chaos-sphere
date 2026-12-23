// Cel shading: light falls in flat steps instead of a smooth gradient.
// Include it in a spatial shader, write ALBEDO (and EMISSION) and set AO to
// ambient_share.
// These defaults are the look of the whole game: change them here, or per
// material for an exception.

group_uniforms cel;
// Surfaces facing the light, those it grazes, and those turned away or in shadow.
uniform float lit_tone : hint_range(0.0, 1.5) = 0.96;
uniform float mid_tone : hint_range(0.0, 1.5) = 0.66;
uniform vec3 shadow_tint : source_color = vec3(0.2, 0.22, 0.42);
// How directly a surface must face the light for each step (1 = straight on).
uniform float lit_from : hint_range(-1.0, 1.0) = 0.66;
uniform float mid_from : hint_range(-1.0, 1.0) = 0.08;
// Just enough blur to keep the edges between steps from looking jagged.
uniform float step_softness : hint_range(0.001, 0.3) = 0.02;
// Size and strength of the hard white highlight (strength 0 = none).
uniform float highlight_size : hint_range(0.0, 1.0) = 0.2;
uniform float highlight_strength : hint_range(0.0, 2.0) = 0.0;
// How much of the sky's light is let in: lower = darker shadows. Pale surfaces
// get part of it back from the project's multi bounce occlusion setting.
uniform float ambient_share : hint_range(0.0, 1.0) = 0.32;
group_uniforms;

void light() {
	float facing = dot(NORMAL, LIGHT);
	float lit = smoothstep(lit_from - step_softness, lit_from + step_softness, facing);
	float mid = smoothstep(mid_from - step_softness, mid_from + step_softness, facing);
	// Lamps fade with distance; the sun only has shadows, which get a hard edge too.
	float reach = ATTENUATION;
	vec3 dark = vec3(0.0);
	if (LIGHT_IS_DIRECTIONAL) {
		reach = smoothstep(0.25, 0.75, ATTENUATION);
		dark = shadow_tint * mid_tone;
	}
	vec3 tone = mix(dark, vec3(mix(mid_tone, lit_tone, lit)), mid * reach);
	DIFFUSE_LIGHT += tone * LIGHT_COLOR / PI;

	float shine = dot(NORMAL, normalize(LIGHT + VIEW));
	float edge = 1.0 - highlight_size * 0.2;
	SPECULAR_LIGHT += smoothstep(edge - 0.004, edge + 0.004, shine) * mid * reach
			* highlight_strength * LIGHT_COLOR / PI;
}
