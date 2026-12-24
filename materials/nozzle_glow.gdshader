shader_type spatial;
render_mode unshaded;
// The mouth of a fire jet: black when it's calm, glowing hotter in steps before
// the flame.

uniform vec4 cold_color : source_color = vec4(0.13, 0.07, 0.1, 1.0);
uniform vec4 warm_color : source_color = vec4(0.9, 0.2, 0.06, 1.0);
uniform vec4 hot_color : source_color = vec4(1.0, 0.85, 0.3, 1.0);
// FireJet sets it.
instance uniform float heat : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float steps = ceil(heat * 3.0) / 3.0;
	vec3 color = mix(cold_color.rgb, warm_color.rgb, clamp(steps * 3.0, 0.0, 1.0));
	ALBEDO = mix(color, hot_color.rgb, clamp(steps * 1.5 - 0.5, 0.0, 1.0));
}
