shader_type spatial;
// What is behind the characters in the character select: two tones in the colours of the one
// who is selected, with their sign drifting across. The next one's sweeps over it from the
// left. On a quad; it fills the screen and is behind everything.
render_mode unshaded, shadows_disabled, fog_disabled, depth_draw_never, cull_disabled;

uniform vec4 color : source_color = vec4(0.95, 0.5, 0.15, 1.0);
uniform sampler2D sign_texture : hint_default_transparent, filter_linear_mipmap, repeat_disable;
uniform vec4 next_color : source_color = vec4(0.1, 0.7, 0.6, 1.0);
uniform sampler2D next_sign_texture : hint_default_transparent, filter_linear_mipmap, repeat_disable;
// 0 = only the first, 1 = only the next.
uniform float sweep : hint_range(0.0, 1.0) = 0.0;
// Where the rays come from, on the screen.
uniform vec2 middle = vec2(0.41, 0.52);
uniform float drift_speed = 0.06;
uniform float ray_speed = 0.05;
// Signs above each other.
uniform float rows = 4.5;
uniform float slant = 0.35;
uniform float edge_width = 0.03;

void vertex() {
	// Just in front of the furthest there is.
	POSITION = vec4(VERTEX.xy * 2.0, 0.000001, 1.0);
}

vec3 look(vec3 base, sampler2D sign_picture, vec2 uv, float aspect) {
	vec2 from = (uv - middle) * vec2(aspect, 1.0);
	// Lighter around the character, darker towards the edges, in steps.
	float reach = length(from);
	vec3 tone = mix(base * 1.12, base * 0.62, floor(clamp(reach * 1.15, 0.0, 0.999) * 5.0) / 4.0);
	// Wide rays, turning slowly.
	float ray = fract(atan(from.y, from.x) / TAU * 12.0 + TIME * ray_speed);
	float soft = fwidth(reach) * 2.0 / max(reach, 0.05);
	float lit = smoothstep(0.0, soft + 0.01, ray) - smoothstep(0.5, 0.51 + soft, ray);
	tone *= mix(0.93, 1.05, lit);
	// The signs, tilted, every other row moved by half.
	vec2 at = mat2(vec2(0.966, 0.259), vec2(-0.259, 0.966)) * (uv * vec2(aspect, 1.0)) * rows;
	at += TIME * drift_speed * vec2(1.0, -1.0) * rows * 0.5;
	at.x += 0.5 * mod(floor(at.y), 2.0);
	vec2 cell = (fract(at) - 0.5) / 0.55 + 0.5;
	float sign_here = textureLod(sign_picture, clamp(cell, 0.0, 1.0), 1.0).a * step(abs(cell.x - 0.5), 0.5) * step(abs(cell.y - 0.5), 0.5);
	return mix(tone, tone * 1.28 + 0.03, sign_here * 0.75);
}

void fragment() {
	float aspect = VIEWPORT_SIZE.x / VIEWPORT_SIZE.y;
	vec3 shown = look(color.rgb, sign_texture, SCREEN_UV, aspect);
	vec3 next = look(next_color.rgb, next_sign_texture, SCREEN_UV, aspect);
	// From the left, slanted like the panels between the menus.
	float along = (SCREEN_UV.x - (1.0 - SCREEN_UV.y) * slant / aspect + slant / aspect) / (1.0 + slant / aspect);
	float front = sweep * (1.0 + 2.0 * edge_width) - edge_width;
	float covered = step(along, front);
	float edge = step(abs(along - front), edge_width * 0.5) * step(0.001, sweep) * step(sweep, 0.999);
	ALBEDO = mix(mix(shown, next, covered), vec3(1.0, 0.95, 0.8), edge);
}
