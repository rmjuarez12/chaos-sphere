shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// Panel with glowing arrows running along it (toward local -Z) in a riveted
// frame. Launchers get their own colour: those throw the ball into the air.

#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/ornament.gdshaderinc"

uniform vec4 base_color : source_color = vec4(0.07, 0.13, 0.27, 1.0);
uniform vec4 boost_color : source_color = vec4(0.2, 1.0, 0.8, 1.0);
uniform vec4 launch_color : source_color = vec4(0.76, 1.0, 0.25, 1.0);
uniform vec4 frame_color : source_color = vec4(0.93, 0.95, 1.0, 1.0);
uniform vec4 rivet_color : source_color = vec4(0.3, 0.33, 0.5, 1.0);
// Metres from one arrow to the next, and metres per second.
uniform float arrow_spacing : hint_range(0.2, 5.0) = 1.0;
uniform float scroll_speed : hint_range(0.0, 20.0) = 2.5;
uniform float glow : hint_range(0.0, 2.0) = 0.5;
// Half the panel's size, and 1 for a launcher; BoostPad sets them.
instance uniform vec2 half_size = vec2(1.5);
instance uniform float launcher : hint_range(0.0, 1.0) = 0.0;

varying vec3 local_position;

void vertex() {
	local_position = VERTEX;
}

void fragment() {
	vec2 p = local_position.xz;
	float pixel = length(fwidth(p)) * 0.7;
	vec3 arrow_color = mix(boost_color.rgb, launch_color.rgb, launcher);
	// The sides trail behind, so the tips point the way it pushes.
	float along = -p.y + abs(p.x) * 0.7;
	float band = abs(fract((along - TIME * scroll_speed) / arrow_spacing) - 0.5) * arrow_spacing;
	float arrow = fill(max(band - arrow_spacing * 0.22, abs(p.x) - half_size.x * 0.72), pixel);
	// Brighter toward the end the ball leaves from.
	float ahead = clamp(0.5 - p.y / half_size.y * 0.5, 0.0, 1.0);
	vec3 color = mix(base_color.rgb, arrow_color * mix(0.7, 1.0, ahead), arrow);

	vec2 to_border = half_size - abs(p);
	float border = min(to_border.x, to_border.y);
	float inside_line = fill(border - 0.24, pixel);
	float frame = fill(border - 0.17, pixel);
	color = mix(color, arrow_color, inside_line);
	color = mix(color, frame_color.rgb, frame);
	float side = to_border.x < to_border.y ? p.y : p.x;
	vec2 rivet = vec2((fract(side * 2.0) - 0.5) * 0.5, border - 0.085);
	color = mix(color, rivet_color.rgb, fill(length(rivet) - 0.04, pixel));

	ALBEDO = color;
	EMISSION = arrow_color * max(arrow * mix(0.5, 1.0, ahead), inside_line) * (1.0 - frame) * glow;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
