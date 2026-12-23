shader_type spatial;
// Cartoon cloud of dust: a few overlapping circles, shaded at the bottom, with
// an ink line around the lot. The colour comes from the particle.
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;

#include "res://shaders/particle_billboard.gdshaderinc"

// Multiplied with the particle's colour.
uniform vec4 shade : source_color = vec4(0.72, 0.76, 0.94, 1.0);

void vertex() {
	MODELVIEW_MATRIX = get_billboard(MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, INSTANCE_CUSTOM.x);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	POSITION = pull_forward(PROJECTION_MATRIX, MODELVIEW_MATRIX * vec4(VERTEX, 1.0), 0.4);
}

float cloud(vec2 p) {
	float d = length(p - vec2(-0.02, 0.1)) - 0.52;
	d = min(d, length(p - vec2(-0.48, -0.16)) - 0.4);
	d = min(d, length(p - vec2(0.46, -0.1)) - 0.44);
	d = min(d, length(p - vec2(0.3, 0.42)) - 0.32);
	return min(d, length(p - vec2(-0.04, -0.4)) - 0.36);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.05;
	float d = cloud(p);
	float bright = inside(cloud(p - vec2(-0.1, -0.16)) + 0.13);
	vec3 fill = COLOR.rgb * mix(shade.rgb, vec3(1.0), bright);
	ALBEDO = mix(ink_color.rgb, fill, inside(d + ink_width));
	ALPHA = inside(d) * COLOR.a;
}
