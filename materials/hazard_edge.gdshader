shader_type spatial;
// The part of a hazard that hurts (spikes, blades): a pale tip or cutting edge
// on a slowly throbbing red.
// UV.y runs from 0 at the tip or edge to 0.5 at the foot, like the side of a
// CylinderMesh.

#include "res://shaders/cel.gdshaderinc"

uniform vec4 hazard_color : source_color = vec4(0.86, 0.08, 0.2, 1.0);
uniform vec4 tip_color : source_color = vec4(1.0, 0.95, 0.9, 1.0);
// Share of the way from the tip to the foot that is pale.
uniform float tip_share : hint_range(0.0, 1.0) = 0.35;
// Throbs per second, and how bright they get.
uniform float throb_speed : hint_range(0.0, 4.0) = 0.7;
uniform float throb_glow : hint_range(0.0, 1.0) = 0.35;
uniform vec4 flash_color : source_color = vec4(1.0, 0.45, 0.2, 1.0);
// 1 right after a hit, fading to 0.
instance uniform float flash : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float along = UV.y * 2.0;
	float blur = max(fwidth(along), 0.0001);
	float foot = smoothstep(tip_share - blur, tip_share + blur, along);
	float throb = 0.5 + 0.5 * sin(TIME * throb_speed * TAU);

	ALBEDO = mix(tip_color.rgb, hazard_color.rgb, foot);
	EMISSION = hazard_color.rgb * foot * throb * throb_glow + flash_color.rgb * flash * 0.8;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
