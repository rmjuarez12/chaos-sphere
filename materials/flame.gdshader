shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Cartoon flame on a cylinder 1 high with radius 1, moved up to start at y 0: a pale core,
// orange around it and red tongues licking at the end.

uniform vec4 core_color : source_color = vec4(1.0, 0.93, 0.5, 1.0);
uniform vec4 middle_color : source_color = vec4(1.0, 0.6, 0.12, 1.0);
uniform vec4 edge_color : source_color = vec4(0.93, 0.24, 0.07, 1.0);

varying vec3 local_position;

void vertex() {
	float up = VERTEX.y + 0.5;
	VERTEX.y = up;
	// Narrow at the nozzle, widest past the middle, closing at the tip.
	float wide = mix(0.55, 1.0, smoothstep(0.0, 0.5, up)) * sqrt(max(1.0 - pow(up, 5.0), 0.0));
	float angle = atan(VERTEX.x, VERTEX.z);
	wide *= 1.0 + 0.14 * sin(up * 11.0 - TIME * 26.0 + angle * 2.0) + 0.08 * sin(up * 19.0 - TIME * 37.0 + angle * 3.0);
	VERTEX.xz *= wide;
	local_position = vec3(angle, up, 0.0);
}

void fragment() {
	// Ragged at the end.
	float tongues = 0.5 + 0.3 * sin(local_position.x * 4.0 + TIME * 9.0) + 0.2 * sin(local_position.x * 3.0 - TIME * 14.0);
	float up = local_position.y;
	if (up > 0.99 - 0.22 * tongues) {
		discard;
	}
	float facing = abs(dot(NORMAL, VIEW)) - up * up * 0.6 + 0.1 * sin(up * 14.0 - TIME * 24.0 + local_position.x * 2.0);
	vec3 color = mix(edge_color.rgb, middle_color.rgb, step(0.15, facing));
	ALBEDO = mix(color, core_color.rgb, step(0.62, facing));
}
