shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;
// What a sword leaves in the air: a crescent, widest at the blade, that runs out along the
// way its tip went. UV.x: 0 = inner end, 1 = tip. UV.y: 0 = at the blade, 1 = gone.

uniform vec4 inner_color : source_color = vec4(1.0, 0.45, 0.55, 0.32);
uniform vec4 rim_color : source_color = vec4(1.0, 0.95, 0.95, 0.75);

void fragment() {
	// From the tip inward, as a share of how wide the crescent still is.
	float width = 1.0 - pow(clamp(UV.y, 0.0, 1.0), 0.75);
	float depth = (1.0 - UV.x) / max(width, 0.001);
	float blur = max(fwidth(depth), 0.0001);
	float rim = 1.0 - smoothstep(0.2 - blur, 0.2, depth);
	vec4 color = mix(inner_color, rim_color, rim);
	ALBEDO = color.rgb;
	ALPHA = color.a * (1.0 - smoothstep(1.0 - blur, 1.0, depth));
}
