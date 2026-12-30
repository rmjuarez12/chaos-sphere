shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Light behind a crack in the sky.

uniform vec4 light_color : source_color = vec4(0.93, 0.78, 1.0, 1.0);

void fragment() {
	ALBEDO = light_color.rgb;
}
