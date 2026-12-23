shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;
// Speed lines behind a spinning blade: hard-edged streaks that taper off.
// UV.x runs along the blade (0 = inner end), UV.y backward from it.

uniform vec4 trail_color : source_color = vec4(1.0, 0.93, 0.93, 0.75);
uniform float streaks : hint_range(1.0, 12.0, 1.0) = 5.0;

void fragment() {
	float lane = UV.x * streaks;
	float id = floor(lane);
	float across = abs(fract(lane) - 0.5) * 2.0;
	// Each streak has its own length and thickness; the outer ones are longer.
	float vary = fract(sin(id * 12.9898) * 43758.5453);
	float length_share = mix(0.45, 1.0, (id + 1.0) / streaks) * mix(0.7, 1.0, vary);
	float thickness = mix(0.35, 0.7, vary) * (1.0 - UV.y / length_share);
	float blur = max(fwidth(across), 0.0001);
	ALBEDO = trail_color.rgb;
	ALPHA = trail_color.a * (1.0 - smoothstep(thickness - blur, thickness + blur, across));
}
