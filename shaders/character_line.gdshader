shader_type spatial;
// Ink lines between the parts of a character, like hair in front of a face: the same
// model again behind itself, a little bigger. Use it as a material's next pass.
// ink_outline.gdshader only draws the line around the whole character.
render_mode unshaded, cull_front, shadows_disabled;

uniform vec4 ink_color : source_color = vec4(0.05, 0.05, 0.13, 1.0);
// In pixels on a 1080p screen.
uniform float thickness : hint_range(0.0, 6.0) = 1.6;
// Never wider than this, so that it doesn't fill small characters far away.
uniform float max_width : hint_range(0.0, 0.05) = 0.008;
uniform float depth_offset : hint_range(0.0, 0.1, 0.001) = 0.012;

void vertex() {
	vec3 at = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float pixel = 2.0 * -at.z / (PROJECTION_MATRIX[1][1] * 1080.0);
	float width = min(thickness * abs(pixel), max_width);
	vec3 outwards = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
	at += outwards * width;
	POSITION = PROJECTION_MATRIX * vec4(at, 1.0);
	// A little further back than it looks, so that it doesn't peek out where parts meet.
	vec4 behind = PROJECTION_MATRIX * vec4(at - vec3(0.0, 0.0, depth_offset), 1.0);
	POSITION.z = behind.z / behind.w * POSITION.w;
}

void fragment() {
	ALBEDO = ink_color.rgb;
	ROUGHNESS = 0.0;  // a character too, for ink_outline.gdshader
}
