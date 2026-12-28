shader_type spatial;
// Pointed window of the ice castle with light behind it, or its gate, painted on
// one flat board. Real bars would make the ink outline flicker.

#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/ornament.gdshaderinc"

uniform vec4 frame_color : source_color = vec4(0.8, 0.92, 1.0, 1.0);
uniform vec4 bar_color : source_color = vec4(0.2, 0.33, 0.66, 1.0);
uniform vec4 inner_color : source_color = vec4(1.0, 0.84, 0.45, 1.0);
uniform vec4 glow_color : source_color = vec4(1.0, 0.72, 0.3, 1.0);
uniform float glow : hint_range(0.0, 4.0) = 0.7;
uniform float frame_width = 0.16;
/// Metres between the bars, and half their width.
uniform float bar_distance = 0.7;
uniform float bar_width = 0.04;
// Half the size of the box; StagePiece sets it.
instance uniform vec3 half_size = vec3(0.5);

varying vec3 local_position;
varying float front;

void vertex() {
	local_position = VERTEX;
	front = NORMAL.z;
}

void fragment() {
	vec2 p = local_position.xy;
	float pixel = length(fwidth(p)) * 0.7;
	// Two circles make the point.
	float wide = half_size.x;
	float shoulder = half_size.y - wide * 1.73;
	float arch = p.y > shoulder ? length(vec2(abs(p.x) + wide, p.y - shoulder)) - wide * 2.0 : abs(p.x) - wide;
	// Only the front: along its sides the outline would flicker.
	if (arch > 0.0 || front < 0.5) {
		discard;
	}
	float border = min(-arch, half_size.y + p.y) - frame_width;
	vec2 bars = abs(fract(p / bar_distance + 0.5) - 0.5) * bar_distance;
	bars.x = abs(p.x) < bar_distance * 0.5 ? abs(p.x) : bars.x;
	float bar = fill(min(bars.x, bars.y) - bar_width, pixel);
	float frame = fill(border, pixel);
	ALBEDO = mix(mix(inner_color.rgb, bar_color.rgb, bar), frame_color.rgb, frame);
	EMISSION = glow_color.rgb * glow * (1.0 - bar) * (1.0 - frame);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
