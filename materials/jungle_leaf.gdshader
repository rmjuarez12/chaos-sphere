shader_type spatial;
// Giant leaf to roll on: a pale midrib, veins and a bright edge, and a warning
// colour toward the tip, where it gives way.

#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/ornament.gdshaderinc"

uniform vec4 leaf_color : source_color = vec4(0.36, 0.72, 0.27, 1.0);
uniform vec4 stripe_color : source_color = vec4(0.47, 0.82, 0.33, 1.0);
uniform vec4 vein_color : source_color = vec4(0.83, 0.95, 0.55, 1.0);
uniform vec4 tip_color : source_color = vec4(0.95, 0.72, 0.25, 1.0);
uniform vec4 under_color : source_color = vec4(0.2, 0.47, 0.25, 1.0);
// Width and length; DroopingLeaf sets it.
instance uniform vec2 leaf_size = vec2(5.0, 6.0);

varying vec3 local_position;
varying vec3 local_normal;

void vertex() {
	local_position = VERTEX;
	local_normal = NORMAL;
}

void fragment() {
	vec3 color = under_color.rgb;
	if (local_normal.y > 0.5) {
		float x = abs(local_position.x);
		float along = -local_position.z;
		float share = along / leaf_size.y;
		float pixel = length(fwidth(local_position.xz)) * 0.7;
		// The veins bend toward the tip.
		float lane = (along - x * 0.75) / 0.95;
		float near = abs(fract(lane) - 0.5) * 0.95 * 0.8;
		color = mod(floor(lane + 0.5), 2.0) < 0.5 ? leaf_color.rgb : stripe_color.rgb;
		color = mix(color, tip_color.rgb, step(0.62 + 0.03 * sin(x * 6.0), share) * 0.55);
		color = mix(color, tip_color.rgb, step(0.78 + 0.03 * sin(x * 6.0), share) * 0.6);
		color = mix(color, vein_color.rgb, fill(0.38 - near + x * 0.012 - 0.03, pixel) * 0.75);
		color = mix(color, vein_color.rgb, fill(x - mix(0.17, 0.04, share), pixel));
	}
	ALBEDO = color;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
