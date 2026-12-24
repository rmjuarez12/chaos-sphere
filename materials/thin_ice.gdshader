shader_type spatial;
// Ice thin enough to see the dark below, with bubbles frozen in and no snow on
// it, so it stands out from ice that holds. Cracks spread from where the ball
// got on, in three steps you can count.

#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/ornament.gdshaderinc"
#include "res://shaders/ice_cracks.gdshaderinc"

uniform vec4 water_color : source_color = vec4(0.13, 0.33, 0.68, 1.0);
uniform vec4 shallow_color : source_color = vec4(0.2, 0.46, 0.8, 1.0);
uniform vec4 rim_color : source_color = vec4(0.55, 0.86, 1.0, 1.0);
uniform vec4 crack_color : source_color = vec4(0.97, 0.99, 1.0, 1.0);
// Half the size of the box; StagePiece sets it.
instance uniform vec3 half_size = vec3(1000.0);
// 0 = whole, 3 = about to break. ThinIce sets these two.
instance uniform float crack_step = 0.0;
instance uniform vec3 crack_from = vec3(0.0);

varying vec3 local_position;
varying vec3 local_normal;
varying vec3 world_position;

void vertex() {
	local_position = VERTEX;
	local_normal = NORMAL;
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec3 draw_top() {
	vec2 p = world_position.xz;
	float pixel = length(fwidth(p)) * 0.7;
	vec2 piece = pieces(p / 1.3);
	vec3 color = mix(water_color.rgb, shallow_color.rgb, step(0.6, piece.y) * 0.6);

	// Bubbles.
	vec2 cell = floor(p / 0.9);
	vec2 spot = hash2(cell + 40.0);
	float bubble = length(p / 0.9 - cell - 0.25 - spot * 0.5) * 0.9 - 0.03 - spot.x * 0.07;
	color = mix(color, rim_color.rgb, fill(abs(bubble) - 0.018, pixel) * step(0.35, spot.y) * 0.8);

	// Each step reaches further and opens wider.
	float reach = crack_step * 1.5 + 0.35 * sin(atan(p.y - crack_from.z, p.x - crack_from.x) * 5.0);
	float open = 0.02 + 0.022 * crack_step;
	float cracks = max(piece.x * 1.3 - open, length(p - crack_from.xz) - reach);
	color = mix(color, crack_color.rgb, fill(cracks, pixel) * step(0.5, crack_step));

	vec2 to_border = half_size.xz - abs(local_position.xz);
	return mix(color, rim_color.rgb, fill(min(to_border.x, to_border.y) - 0.1, pixel));
}

void fragment() {
	if (local_normal.y > 0.5) {
		ALBEDO = draw_top();
	} else {
		ALBEDO = mix(shallow_color.rgb, rim_color.rgb, 0.4);
	}
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
