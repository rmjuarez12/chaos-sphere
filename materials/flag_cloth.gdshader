shader_type spatial;
render_mode cull_disabled;
// Flag with a snowy peak on it. It waves in the wind, more the farther it is
// from its pole.

#include "res://shaders/cel.gdshaderinc"

uniform vec4 color : source_color = vec4(0.9, 0.25, 0.27, 1.0);
uniform vec4 peak_color : source_color = vec4(1.0, 0.97, 0.92, 1.0);
uniform float width = 1.6;

void vertex() {
	float out_share = UV.x;
	float phase = UV.x * width * 3.2 - TIME * 5.0 + NODE_POSITION_WORLD.x;
	VERTEX.z += sin(phase) * 0.16 * out_share * width;
	VERTEX.y -= out_share * out_share * 0.08 * width;
}

void fragment() {
	// Two peaks, side by side.
	float across = (UV.x - 0.5) * 1.75;
	float peak = max(0.72 - 1.35 * abs(across + 0.1), 0.5 - 1.35 * abs(across - 0.24));
	float up = 1.0 - UV.y;
	ALBEDO = mix(color.rgb, peak_color.rgb, step(0.2, up) * step(up, peak + 0.08));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
