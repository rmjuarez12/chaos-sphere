shader_type canvas_item;
// Covers everything outside a circle in the middle, with a colored rim.

uniform vec2 screen_size = vec2(1152.0, 648.0);
uniform float radius = 0.0; // of the open circle, in pixels
uniform float rim_width = 10.0;
uniform vec4 cover_color : source_color = vec4(0.02, 0.02, 0.025, 1.0);
uniform vec4 rim_color : source_color = vec4(0.2, 0.85, 0.45, 1.0);

void fragment() {
	float outside = distance(UV * screen_size, screen_size * 0.5) - radius;
	COLOR = mix(rim_color, cover_color, smoothstep(rim_width - 1.0, rim_width + 1.0, outside));
	COLOR.a = smoothstep(-1.0, 1.0, outside);
}
