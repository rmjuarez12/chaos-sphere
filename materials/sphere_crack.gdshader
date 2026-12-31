shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Light behind the cracks in the Chaos Ball. They grow from where it was hit:
// UV.x says how far along a crack this is.

uniform vec4 light_color : source_color = vec4(1.0, 0.93, 1.0, 1.0);
// 0 = no cracks yet, 1 = all around the ball.
uniform float progress : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	if (UV.x > progress || progress <= 0.0) {
		discard;
	}
	ALBEDO = light_color.rgb;
}
