shader_type spatial;
// Ink lines around everything solid, on a quad that covers the screen: where
// the depth jumps (silhouettes) and where the surface bends sharply (creases).
// See-through things have no depth, so they get no lines; the ball's shell
// draws its own. Needs the Forward+ renderer (normal texture).
render_mode unshaded, shadows_disabled, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled;

uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D normal_texture : hint_normal_roughness_texture, repeat_disable, filter_nearest;

uniform vec4 ink_color : source_color = vec4(0.05, 0.05, 0.13, 1.0);
// In pixels on a 1080p screen; grows and shrinks with the resolution.
uniform float thickness : hint_range(0.5, 6.0) = 2.0;
// Higher = only bigger jumps in depth get a line.
uniform float depth_threshold : hint_range(0.001, 0.5) = 0.03;
// Higher = only sharper creases get a line.
uniform float crease_threshold : hint_range(0.01, 2.0) = 0.35;
// The same for the depth inside characters, where small jumps would be clutter.
uniform float character_depth_threshold : hint_range(0.001, 0.5) = 0.09;
// Lines thin out over this distance, so faraway platforms don't turn black.
uniform float fade_start : hint_range(0.0, 300.0) = 15.0;
uniform float fade_end : hint_range(1.0, 600.0) = 110.0;
uniform float far_strength : hint_range(0.0, 1.0) = 0.25;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float depth_at(vec2 uv) {
	return texture(depth_texture, uv).r;
}

vec3 normal_at(vec2 uv) {
	return texture(normal_texture, uv).xyz * 2.0 - 1.0;
}

void fragment() {
	vec2 reach = max(thickness * 0.5 * VIEWPORT_SIZE.y / 1080.0, 0.5) / VIEWPORT_SIZE;
	vec2 x = vec2(reach.x, 0.0);
	vec2 y = vec2(0.0, reach.y);

	// The raw depth is 1 / distance, which changes evenly across a flat surface
	// however steeply it is seen. So only its bends count, not its slope.
	float center = depth_at(SCREEN_UV);
	float left = depth_at(SCREEN_UV - x);
	float right = depth_at(SCREEN_UV + x);
	float up = depth_at(SCREEN_UV - y);
	float down = depth_at(SCREEN_UV + y);
	float nearest = max(center, max(max(left, right), max(up, down)));
	if (nearest <= 0.0) {
		discard;  // only sky
	}
	float bend = max(abs(left + right - 2.0 * center), abs(up + down - 2.0 * center)) / nearest;
	// Characters mark themselves with a roughness of 0 (no effect on their look).
	bool is_character = center > 0.0 && texture(normal_texture, SCREEN_UV).a < 0.1;
	float threshold = is_character ? character_depth_threshold : depth_threshold;
	float silhouette = smoothstep(threshold, threshold * 2.0, bend);

	float crease = 0.0;
	if (!is_character && min(center, min(min(left, right), min(up, down))) > 0.0) {
		vec3 across = normal_at(SCREEN_UV - x) - normal_at(SCREEN_UV + x);
		vec3 along = normal_at(SCREEN_UV - y) - normal_at(SCREEN_UV + y);
		float turn = max(dot(across, across), dot(along, along));
		crease = smoothstep(crease_threshold, crease_threshold * 1.5, turn);
	}

	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, nearest, 1.0);
	float distance_away = length(view.xyz / view.w);
	float strength = mix(1.0, far_strength, smoothstep(fade_start, fade_end, distance_away));
	ALBEDO = ink_color.rgb;
	ALPHA = max(silhouette, crease) * strength * ink_color.a;
}
