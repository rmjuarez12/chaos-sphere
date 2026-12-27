shader_type spatial;
// The golem's rock: dark plates with magma in the cracks, which open and glow
// the hotter it gets.

#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/ornament.gdshaderinc"
#include "res://shaders/ice_cracks.gdshaderinc"

uniform vec4 stone_color : source_color = vec4(0.42, 0.33, 0.4, 1.0);
uniform vec4 shade_color : source_color = vec4(0.32, 0.24, 0.32, 1.0);
uniform vec4 glow_color : source_color = vec4(1.0, 0.5, 0.1, 1.0);
uniform float plate_size : hint_range(0.2, 5.0) = 1.7;
// 0 = calm, 1 = about to strike, or hurt.
instance uniform float heat : hint_range(0.0, 1.0) = 0.0;

varying vec3 local_position;
varying vec3 local_normal;

void vertex() {
	local_position = VERTEX;
	local_normal = NORMAL;
}

void fragment() {
	// Drawn onto each face from the side it faces most.
	vec3 facing = abs(local_normal);
	vec2 p = local_position.xz;
	if (facing.x > facing.y && facing.x > facing.z) {
		p = local_position.zy + 7.0;
	} else if (facing.z > facing.y) {
		p = local_position.xy + 13.0;
	}
	p = p / plate_size + 20.0;
	float pixel = length(fwidth(p)) * 0.7;
	vec2 piece = pieces(p);
	vec3 color = mix(stone_color.rgb, shade_color.rgb, step(0.5, piece.y));
	float crack = fill(piece.x - 0.035 - 0.035 * heat, pixel);
	ALBEDO = mix(color, vec3(0.0), crack);
	EMISSION = mix(glow_color.rgb * 0.75, vec3(1.0, 0.62, 0.16), heat) * crack;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
