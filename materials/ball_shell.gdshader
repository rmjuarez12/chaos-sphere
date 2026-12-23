shader_type spatial;
// See-through shell for the player ball: lighter in the middle and stronger
// toward the silhouette (fresnel), so the character inside stays visible while
// the ball still reads as a solid sphere. It is split into two halves (tint and
// a second colour, white by default) painted in the mesh's own space, so the
// halves turn with the ball and make its spin easy to read.
// Drawn like a cartoon: flat highlights, a crescent of shade and an ink line
// around it (the screen-wide ink lines skip see-through things).
render_mode unshaded, blend_mix, depth_draw_opaque, cull_back;

// Colour of one half of the ball.
uniform vec4 tint : source_color = vec4(0.15, 0.5, 1.0, 1.0);
// Colour of the other half.
uniform vec4 second_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
// Width of the soft blend where the halves meet (share of the radius; 0 = hard line).
uniform float split_softness : hint_range(0.0, 0.5) = 0.04;
// Opacity where the surface faces the camera.
uniform float center_alpha : hint_range(0.0, 1.0) = 0.3;
// Opacity at the silhouette.
uniform float edge_alpha : hint_range(0.0, 1.0) = 0.75;
// Higher = the bright rim is thinner.
uniform float fresnel_power : hint_range(0.5, 8.0) = 3.0;

group_uniforms shine;
// Strength of the flat white highlights.
uniform float glint_strength : hint_range(0.0, 1.0) = 0.95;
// Size of the big one (share of the radius).
uniform float glint_size : hint_range(0.0, 0.6) = 0.17;
// Where it sits, as a direction in view space (x right, y up, z toward the camera).
uniform vec3 glint_direction = vec3(-0.45, 0.55, 0.7);
// Opacity of the crescent of shade on the side away from it.
uniform float shade_alpha : hint_range(0.0, 1.0) = 0.22;
uniform vec4 shade_color : source_color = vec4(0.12, 0.16, 0.42, 1.0);
group_uniforms;

group_uniforms outline;
uniform vec4 ink_color : source_color = vec4(0.05, 0.05, 0.13, 1.0);
// Share of the radius.
uniform float ink_width : hint_range(0.0, 0.2) = 0.035;
group_uniforms;

varying vec3 local_position;

void vertex() {
	local_position = VERTEX;
}

// 1 inside the shape, 0 outside, with an edge one pixel wide.
float inside(float distance_in) {
	return clamp(distance_in / max(fwidth(distance_in), 0.0001) + 0.5, 0.0, 1.0);
}

void fragment() {
	// NORMAL is in view space here, so the highlights stay put as the ball rolls.
	vec3 normal = normalize(NORMAL);
	float facing = clamp(dot(normal, VIEW), 0.0, 1.0);
	// 0 in the middle of the ball, 1 at its silhouette.
	float from_middle = sqrt(1.0 - facing * facing);

	// Halves split by the mesh's own y = 0 plane, so they rotate with the ball.
	float height = normalize(local_position).y;
	float half_blend = split_softness > 0.0
		? smoothstep(-split_softness, split_softness, height)
		: step(0.0, height);
	vec3 color = mix(second_color.rgb, tint.rgb, half_blend);
	float alpha = mix(center_alpha, edge_alpha, pow(1.0 - facing, fresnel_power));

	vec3 toward_glint = normalize(glint_direction);
	float shade = inside(-dot(normal, toward_glint) - 0.12) * shade_alpha;
	color = mix(color, shade_color.rgb, shade);
	alpha = max(alpha, shade);

	float glint = inside(glint_size - distance(normal, toward_glint));
	vec3 toward_small = normalize(toward_glint + vec3(0.42, 0.12, 0.0));
	glint = max(glint, inside(glint_size * 0.4 - distance(normal, toward_small))) * glint_strength;
	color = mix(color, vec3(1.0), glint);
	alpha = max(alpha, glint);

	float ink = inside(from_middle - (1.0 - ink_width)) * ink_color.a;
	ALBEDO = mix(color, ink_color.rgb, ink);
	ALPHA = max(alpha, ink);
}
