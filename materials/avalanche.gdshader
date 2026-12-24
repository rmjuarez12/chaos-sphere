shader_type spatial;
// Tumbling snow. Its balls shrink away close to the camera, which rolls along
// right in front of it and would see nothing else. (Fading them out would fill
// them with holes, and every hole would get an ink line.)
#include "res://shaders/cel.gdshaderinc"

uniform vec4 color : source_color = vec4(0.97, 0.99, 1.0, 1.0);
uniform vec4 shade_color : source_color = vec4(0.62, 0.78, 0.95, 1.0);
uniform float fade_near = 8.0;
uniform float fade_far = 13.0;

varying float up;

void vertex() {
	VERTEX *= smoothstep(fade_near, fade_far, distance(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD));
	up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y;
}

void fragment() {
	ALBEDO = mix(shade_color.rgb, color.rgb, step(-0.15, up));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
