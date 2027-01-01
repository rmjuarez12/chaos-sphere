shader_type spatial;
// Skin of the giant serpent: a pale belly with plates, green sides with scales, and
// diamonds along its back. UV.x is how far around it is (0 and 1 = the belly,
// 0.5 = the back), UV.y how far along it in metres.

#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/ornament.gdshaderinc"
#include "res://materials/mist.gdshaderinc"

uniform vec4 skin_color : source_color = vec4(0.2, 0.74, 0.47, 1.0);
uniform vec4 scale_color : source_color = vec4(0.07, 0.47, 0.4, 1.0);
uniform vec4 diamond_color : source_color = vec4(1.0, 0.76, 0.24, 1.0);
uniform vec4 heart_color : source_color = vec4(0.97, 0.34, 0.33, 1.0);
uniform vec4 belly_color : source_color = vec4(1.0, 0.94, 0.74, 1.0);
uniform vec4 plate_color : source_color = vec4(0.93, 0.76, 0.5, 1.0);
/// Metres from one diamond to the next.
uniform float diamond_length = 2.4;
/// Off for the head, which has no such UVs.
uniform bool has_pattern = true;
/// Where it lies between the camera and this place (the ball) it opens up; the last one
/// is how wide, 0 = not at all.
instance uniform vec4 window = vec4(0.0);

void fragment() {
	if (window.w > 0.0 && !IN_SHADOW_PASS) {
		vec3 place = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec3 to_ball = window.xyz - CAMERA_POSITION_WORLD;
		float share = dot(place - CAMERA_POSITION_WORLD, to_ball) / dot(to_ball, to_ball);
		// Narrower toward the camera, so that it's a circle around the ball on the screen. Not
		// where it only touches the ball from behind.
		if (share < 0.88 && length(place - CAMERA_POSITION_WORLD - to_ball * share) < window.w * share) {
			discard;
		}
	}
	vec3 color = skin_color.rgb;
	if (has_pattern) {
		float pixel = max(fwidth(UV.y), 0.002);
		float from_back = abs(UV.x - 0.5) * 7.0;
		// A few scales here and there, like small smiles.
		vec2 tile = vec2(UV.x * 9.0, UV.y * 0.95);
		tile.x += 0.5 * step(1.0, mod(tile.y, 2.0));
		vec2 cell = (fract(tile) - vec2(0.5, 0.35)) * vec2(0.8, 1.05);
		float smile = max(abs(length(cell) - 0.2) - 0.045, -cell.y);
		color = mix(color, scale_color.rgb, fill(smile, pixel) * (1.0 - smoothstep(0.03, 0.12, pixel)));
		float along = abs(fract(UV.y / diamond_length) - 0.5) * diamond_length;
		// With round corners.
		float diamond = pow(pow(along, 1.45) + pow(from_back * 0.9, 1.45), 1.0 / 1.45) - 0.92;
		color = mix(color, scale_color.rgb, fill(diamond - 0.16, pixel));
		color = mix(color, diamond_color.rgb, fill(diamond, pixel));
		color = mix(color, heart_color.rgb, fill(diamond + 0.46, pixel));
		vec3 belly = mix(belly_color.rgb, plate_color.rgb, fill(abs(fract(UV.y * 1.4) - 0.5) / 1.4 - 0.05, pixel));
		color = mix(color, belly, fill(0.3 - abs(UV.x - 0.5), fwidth(from_back) / 7.0 + 0.0001));
	}
	float mist = mist_at(VERTEX);
	ALBEDO = color * (1.0 - mist);
	EMISSION = mist_color * mist;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
