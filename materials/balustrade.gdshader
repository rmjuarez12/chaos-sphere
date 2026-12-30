shader_type spatial;
// Guard rail: a stone wall with a row of pointed arches, a foot and a cap.
// The arches grow with the wall and always fit its length.

#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/ornament.gdshaderinc"

uniform vec4 stone_color : source_color = vec4(0.92, 0.94, 0.98, 1.0);
uniform vec4 recess_color : source_color = vec4(0.45, 0.55, 0.78, 1.0);
uniform vec4 cap_color : source_color = vec4(0.93, 0.78, 0.45, 1.0);
// Half the size of the box, and 1 for the cap on top; GuardRail sets them. In between
// is a plain wall without arches (RailPosts).
instance uniform vec3 half_size = vec3(1.0);
instance uniform float cap : hint_range(0.0, 1.0) = 0.0;

varying vec3 local_position;
varying vec3 local_normal;

void vertex() {
	local_position = VERTEX;
	local_normal = NORMAL;
}

void fragment() {
	vec3 color = stone_color.rgb;
	if (cap > 0.5) {
		color = cap_color.rgb;
	} else if (cap < 0.1 && abs(local_normal.x) > 0.5) {
		float height = half_size.y * 2.0;
		float up = local_position.y + half_size.y;
		float pixel = length(fwidth(local_position.zy)) * 0.7;
		float wanted = clamp(height * 0.55, 0.3, 1.4);
		float spacing = half_size.z * 2.0 / max(round(half_size.z * 2.0 / wanted), 1.0);
		float half_width = spacing * 0.3;
		float z = local_position.z + half_size.z;
		float foot = height * 0.16;
		float closes_at = height * 0.86 - half_width * 1.37;
		vec2 p = vec2((fract(z / spacing) - 0.5) * spacing, up - closes_at);
		float arch = pointed_arch(p, half_width, closes_at - foot);
		float detail = 1.0 - smoothstep(0.15, 0.5, pixel / spacing);
		color = mix(color, recess_color.rgb, mix(0.45, fill(arch, pixel), detail));
		color = mix(color, stone_color.rgb, fill(up - foot, pixel));
		color = mix(color, recess_color.rgb, fill(abs(up - foot * 0.75) - 0.012, pixel) * detail);
	}
	ALBEDO = color;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
