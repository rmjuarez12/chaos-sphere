shader_type spatial;
// Cartoon star for impacts: five points drawn from a distance function (no
// texture needed), one half in shade, with an ink line. The colour comes from
// the particle.
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;

#include "res://shaders/particle_billboard.gdshaderinc"

// Point length: lower = sharper, thinner points.
uniform float point_inset : hint_range(0.1, 1.0) = 0.45;
// The half in shade, multiplied with the particle's colour.
uniform vec4 shade : source_color = vec4(1.0, 0.72, 0.4, 1.0);

void vertex() {
	MODELVIEW_MATRIX = get_billboard(MODEL_MATRIX, VIEW_MATRIX, INV_VIEW_MATRIX, INSTANCE_CUSTOM.x);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	POSITION = pull_forward(PROJECTION_MATRIX, MODELVIEW_MATRIX * vec4(VERTEX, 1.0), 0.3);
}

// Signed distance to a five-pointed star of outer radius r (Inigo Quilez).
float star_distance(vec2 p, float r, float inset) {
	const vec2 k1 = vec2(0.809016994375, -0.587785252292);
	const vec2 k2 = vec2(-k1.x, k1.y);
	p.x = abs(p.x);
	p -= 2.0 * max(dot(k1, p), 0.0) * k1;
	p -= 2.0 * max(dot(k2, p), 0.0) * k2;
	p.x = abs(p.x);
	p.y -= r;
	vec2 ba = inset * vec2(-k1.y, k1.x) - vec2(0.0, 1.0);
	float h = clamp(dot(p, ba) / dot(ba, ba), 0.0, r);
	return length(p - ba * h) * sign(p.y * ba.x - p.x * ba.y);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	p.y = -p.y;  // UV runs downward; keep a point at the top.
	float d = star_distance(p, 0.95, point_inset);
	vec3 fill = COLOR.rgb * mix(vec3(1.0), shade.rgb, inside(-p.x));
	ALBEDO = mix(ink_color.rgb, fill, inside(d + ink_width));
	ALPHA = inside(d) * COLOR.a;
}
