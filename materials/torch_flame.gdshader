shader_type spatial;
render_mode unshaded, shadows_disabled;
// Cartoon flame of a torch: sways and licks, with a pale heart, orange around it and a
// red rim. Small tongues come off its tip and shrink as they rise. See TorchFlame.

uniform vec4 heart_color : source_color = vec4(1.0, 0.95, 0.58, 1.0);
uniform vec4 middle_color : source_color = vec4(1.0, 0.66, 0.13, 1.0);
uniform vec4 rim_color : source_color = vec4(0.95, 0.31, 0.09, 1.0);
uniform float speed : hint_range(0.0, 5.0) = 1.0;

varying float heat;

void vertex() {
	vec3 place = MODEL_MATRIX[3].xyz;
	float seed = place.x * 1.7 + place.z * 2.3;
	float time = TIME * speed + seed;
	float up = UV.y;
	float angle = UV.x * TAU;
	if (UV2.x < 0.5) {
		// Tongues that run upward around it, and the tip bends the most.
		float lick = sin(angle * 3.0 + time * 2.6 - up * 5.0) * 0.6 + sin(angle * 2.0 - time * 3.7 - up * 7.0) * 0.4;
		VERTEX.xz *= 1.0 + 0.26 * lick * smoothstep(0.05, 0.6, up);
		float bend = up * up * 0.2;
		VERTEX.x += bend * (sin(time * 4.1 - up * 3.0) + 0.5 * sin(time * 7.3));
		VERTEX.z += bend * (cos(time * 3.6 - up * 3.0) + 0.5 * sin(time * 6.1 + 1.0));
		VERTEX.y *= 0.95 + 0.07 * sin(time * 8.3) + 0.05 * sin(time * 13.1);
		heat = 1.0 - up;
	} else {
		float age = fract(time * 0.62 + UV2.x / 3.0);
		float size = 0.24 * sin(age * PI) * (1.0 - age * 0.45);
		VERTEX *= size;
		VERTEX.y += mix(0.5, 1.42, age);
		VERTEX.x += 0.2 * sin(time * 3.0 + UV2.x * 2.4) * (0.4 + age);
		VERTEX.z += 0.2 * cos(time * 2.6 + UV2.x * 2.4) * (0.4 + age);
		heat = 0.42 - age * 0.35;
	}
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float glow = facing * 0.62 + heat * 0.58;
	vec3 color = mix(rim_color.rgb, middle_color.rgb, step(0.56, glow));
	ALBEDO = mix(color, heart_color.rgb, step(0.93, glow));
}
