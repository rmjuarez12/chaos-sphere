shader_type spatial;
// Bobsled track: arrows down the middle, bands across the walls that rush past,
// and bright lines along the lanes and lips.
// UV (from HalfPipe): x = metres from the middle, y = metres along the track.
// UV2: x = -1 left lip .. 1 right lip, y = 1 on the side the ball rolls on.

#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/ornament.gdshaderinc"

uniform vec4 lane_color : source_color = vec4(0.36, 0.25, 0.68, 1.0);
uniform vec4 band_color_a : source_color = vec4(0.82, 0.8, 0.96, 1.0);
uniform vec4 band_color_b : source_color = vec4(0.55, 0.43, 0.87, 1.0);
uniform vec4 arrow_color : source_color = vec4(0.45, 0.9, 0.95, 1.0);
uniform vec4 trim_color : source_color = vec4(0.93, 0.78, 0.45, 1.0);
uniform float lane_half_width : hint_range(0.2, 5.0) = 1.3;
uniform float band_length : hint_range(0.5, 10.0) = 2.5;

void fragment() {
	vec3 color = lane_color.rgb * 0.7;
	if (UV2.y > 0.5) {
		float pixel = length(fwidth(UV)) * 0.7;
		float aside = abs(UV.x);
		// Slanted like the arrows, so both point down the track.
		float along = (UV.y + aside * 0.6) / band_length;
		float band = abs(fract(along * 0.5) - 0.5) * 2.0;
		color = mix(band_color_a.rgb, band_color_b.rgb, fill((band - 0.5) * band_length, pixel));

		vec3 lane = lane_color.rgb;
		float arrow = abs(fract(along) - 0.5) * band_length - band_length * 0.17;
		lane = mix(lane, arrow_color.rgb, fill(max(arrow, aside - lane_half_width * 0.7), pixel));
		color = mix(color, lane, fill(aside - lane_half_width, pixel));
		color = mix(color, trim_color.rgb, fill(abs(aside - lane_half_width) - 0.07, pixel));
		float lip = fwidth(UV2.x);
		color = mix(color, trim_color.rgb, fill(0.95 - abs(UV2.x), lip));
	}
	ALBEDO = color;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
