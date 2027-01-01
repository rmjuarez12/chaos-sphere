shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, depth_draw_never;
// Where a rock is about to come down: a ring that a disc grows into.

instance uniform float filled = 0.0;

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float ring = step(0.84, d) * step(d, 1.0);
	float disc = step(d, filled * 0.84);
	if (ring + disc < 0.5) {
		discard;
	}
	ALBEDO = mix(vec3(0.42, 0.03, 0.03), vec3(1.0, 0.78, 0.2), ring);
	ALBEDO = mix(ALBEDO, vec3(1.0, 0.35, 0.08), step(0.9, filled) * disc);
}
