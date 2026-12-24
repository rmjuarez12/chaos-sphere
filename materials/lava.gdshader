shader_type spatial;
render_mode unshaded;
// Cartoon lava: dark plates of crust drifting on a bright glow, in flat colours.

#include "res://shaders/ornament.gdshaderinc"
#include "res://shaders/ice_cracks.gdshaderinc"

uniform vec4 glow_color : source_color = vec4(1.0, 0.7, 0.2, 1.0);
uniform vec4 hot_color : source_color = vec4(0.93, 0.33, 0.07, 1.0);
uniform vec4 crust_color : source_color = vec4(0.5, 0.1, 0.07, 1.0);
uniform vec4 dark_crust_color : source_color = vec4(0.36, 0.06, 0.08, 1.0);
// Across a plate of crust.
uniform float plate_size : hint_range(0.5, 20.0) = 5.0;
// How fast the crust moves, along world X and Z. LavaPool sets it.
instance uniform vec2 flow = vec2(-0.25, -0.1);

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_position.xz;
	p += vec2(sin(p.y * 0.35 + TIME * 0.5), cos(p.x * 0.3 + TIME * 0.4)) * 0.35;
	p = (p - flow * TIME) / plate_size;
	float pixel = length(fwidth(p)) * 0.7;
	vec2 plate = pieces(p);
	// The gaps breathe.
	float open = 0.06 + 0.03 * sin(TIME * 1.3 + plate.y * 20.0);
	vec3 color = mix(crust_color.rgb, dark_crust_color.rgb, step(0.55, plate.y));
	color = mix(color, hot_color.rgb, fill(plate.x - open * 1.5, pixel));
	color = mix(color, glow_color.rgb, fill(plate.x - open * 0.5, pixel));
	ALBEDO = color;
}
