shader_type spatial;
render_mode cull_disabled;
// Banner of the ice castle: a snowflake on dark cloth with a light border. It
// ends in a point and sways a little.

#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/ornament.gdshaderinc"

uniform vec4 cloth_color : source_color = vec4(0.42, 0.24, 0.66, 1.0);
uniform vec4 border_color : source_color = vec4(0.86, 0.93, 1.0, 1.0);
uniform int motif : hint_enum("Compass star", "Gear", "Rose window", "Gothic cross", "Magic circle", "Snowflake", "Flame", "Leaf") = 5;
uniform vec2 size = vec2(1.8, 4.6);

void vertex() {
	VERTEX.z += sin(TIME * 1.3 + NODE_POSITION_WORLD.x + NODE_POSITION_WORLD.z + UV.y * 3.0) * 0.07 * UV.y;
}

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * size.x, UV.y * size.y);
	float pixel = length(fwidth(p)) * 0.7;
	float low = size.y - abs(p.x) * 0.9;
	if (p.y > low) {
		discard;
	}
	float border = min(size.x * 0.5 - abs(p.x), min(p.y, (low - p.y) * 0.74)) - 0.13;
	vec3 color = mix(cloth_color.rgb, border_color.rgb, fill(border, pixel));
	float flake = motif_shape(motif, p - vec2(0.0, size.y * 0.42), size.x * 0.33);
	ALBEDO = mix(color, border_color.rgb, fill(flake, pixel));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
