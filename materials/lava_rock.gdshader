shader_type spatial;
// Rock floating on lava: dark, with cracks that open and glow the deeper it
// sinks, so you can see how much time is left.

#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/ornament.gdshaderinc"
#include "res://shaders/ice_cracks.gdshaderinc"

uniform vec4 stone_color : source_color = vec4(0.5, 0.42, 0.48, 1.0);
uniform vec4 shade_color : source_color = vec4(0.4, 0.32, 0.4, 1.0);
uniform vec4 rim_color : source_color = vec4(0.74, 0.64, 0.66, 1.0);
uniform vec4 crack_color : source_color = vec4(0.2, 0.12, 0.17, 1.0);
uniform vec4 glow_color : source_color = vec4(1.0, 0.55, 0.12, 1.0);
// SinkingRock sets it: 0 = afloat, 1 = gone.
instance uniform float heat : hint_range(0.0, 1.0) = 0.0;

varying vec3 local_position;
varying vec3 local_normal;

void vertex() {
	local_position = VERTEX;
	local_normal = NORMAL;
}

void fragment() {
	vec3 color = shade_color.rgb * 0.7;
	float lit = 0.0;
	if (local_normal.y > 0.95) {
		vec2 p = local_position.xz / 1.1 + 20.0;
		float pixel = length(fwidth(p)) * 0.7;
		vec2 piece = pieces(p);
		color = mix(stone_color.rgb, shade_color.rgb, step(0.5, piece.y));
		float crack = fill(piece.x - 0.03 - 0.13 * heat, pixel);
		lit = crack * step(0.08, heat);
		color = mix(color, crack_color.rgb, crack);
	} else if (local_normal.y > 0.3) {
		color = rim_color.rgb;  // the sloping edge
	} else {
		// Red-hot where it touches the lava.
		lit = step(local_position.y, -0.45 + 0.12 * sin(local_position.x * 5.0 + local_position.z * 4.0));
	}
	ALBEDO = mix(color, vec3(0.0), lit);
	EMISSION = glow_color.rgb * lit;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
