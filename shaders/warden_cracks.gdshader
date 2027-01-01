shader_type spatial;
// The Warden's armor once it has burst: the light of the worlds that it has taken shines
// out of the cracks, in the color of one world here and of another one there.

#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/golem_rock.gdshaderinc"

uniform vec4 gear_color : source_color = vec4(1.0, 0.78, 0.25, 1.0);
uniform vec4 ice_color : source_color = vec4(0.35, 0.88, 1.0, 1.0);
uniform vec4 jungle_color : source_color = vec4(0.45, 1.0, 0.4, 1.0);
uniform vec4 volcano_color : source_color = vec4(1.0, 0.4, 0.12, 1.0);

varying vec3 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec3 color;
	vec3 glow;
	paint_rock(at, color, glow);
	float crack = clamp(max(glow.r, max(glow.g, glow.b)) * 1.2, 0.0, 1.0);
	// Not everywhere.
	float here = smoothstep(-0.25, 0.1, sin(at.x * 1.9 + at.y * 0.7) + sin(at.y * 1.7 - at.z * 1.3) * 0.8);
	float which = fract(dot(at, vec3(0.17, 0.23, 0.13)) + 0.25 * sin(at.x + at.z) + TIME * 0.05) * 4.0;
	vec3 world = which < 1.0 ? gear_color.rgb : which < 2.0 ? ice_color.rgb : which < 3.0 ? jungle_color.rgb : volcano_color.rgb;
	float beat = 0.85 + 0.15 * sin(TIME * 4.0 + at.y * 2.0);
	// Without light, a crack is just closed.
	ALBEDO = mix(stone_color.rgb, color, here);
	EMISSION = world * crack * here * beat;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
