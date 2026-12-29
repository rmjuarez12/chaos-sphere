shader_type spatial;
render_mode cull_disabled;
// Banner of the smiths: a hammer on red cloth with a gold border. Its end is
// singed and torn, and it sways a little.

#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/ornament.gdshaderinc"

uniform vec4 cloth_color : source_color = vec4(0.66, 0.13, 0.13, 1.0);
uniform vec4 border_color : source_color = vec4(0.95, 0.68, 0.24, 1.0);
uniform vec4 singed_color : source_color = vec4(0.16, 0.07, 0.1, 1.0);
uniform vec2 size = vec2(2.4, 6.4);

void vertex() {
	VERTEX.z += sin(TIME * 1.3 + NODE_POSITION_WORLD.x + NODE_POSITION_WORLD.z + UV.y * 3.0) * 0.08 * UV.y;
}

float bar(vec2 p, vec2 half_size) {
	vec2 d = abs(p) - half_size;
	return max(d.x, d.y);
}

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * size.x, UV.y * size.y);
	float pixel = length(fwidth(p)) * 0.7;
	float across = p.x / size.x * 5.0;
	float torn = size.y - size.x * (0.1 + 0.34 * abs(fract(across + 0.5) - 0.5) * 2.0 + 0.12 * sin(across * 2.3 + 1.0));
	if (p.y > torn) {
		discard;
	}
	float border = min(size.x * 0.5 - abs(p.x), p.y) - size.x * 0.07;
	vec3 color = mix(cloth_color.rgb, border_color.rgb, fill(border, pixel));
	vec2 q = (p - vec2(0.0, size.y * 0.4)) / size.x;
	float hammer = min(bar(q - vec2(0.0, 0.1), vec2(0.045, 0.32)), bar(q + vec2(0.0, 0.2), vec2(0.26, 0.11)));
	color = mix(color, border_color.rgb, fill(hammer, pixel / size.x));
	color = mix(color, singed_color.rgb, fill(torn - p.y - size.x * 0.13, pixel));
	ALBEDO = color;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
