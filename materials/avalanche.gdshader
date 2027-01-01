shader_type spatial;
// Lumps and clouds of tumbling snow. They shrink away close to the camera, which would see
// nothing else. (Fading them out would fill them with holes, and every hole would get an
// ink line.)
#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/snow_shape.gdshaderinc"

uniform vec4 color : source_color = vec4(0.97, 0.99, 1.0, 1.0);
uniform vec4 shade_color : source_color = vec4(0.66, 0.81, 0.97, 1.0);
uniform float fade_near = 3.0;
uniform float fade_far = 8.0;
// How far from round they are.
uniform float lumps : hint_range(0.0, 1.0) = 0.4;

varying float up;

void vertex() {
	vec3 around = normalize(VERTEX);
	float seed = float(INSTANCE_ID) * 3.7;
	float lump = snow_noise(vec2(atan(around.x, around.z) * 1.6 + seed, around.y * 2.4 + seed));
	VERTEX *= 1.0 + (lump - 0.5) * lumps * 2.0 * (1.0 - around.y * around.y);
	VERTEX *= smoothstep(fade_near, fade_far, distance(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD));
	up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y + (lump - 0.5) * 0.5;
}

void fragment() {
	ALBEDO = mix(shade_color.rgb, color.rgb, step(-0.05, up));
	// A roughness of 0 keeps the ink lines to the outline of them all (see ink_outline).
	ROUGHNESS = 0.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
