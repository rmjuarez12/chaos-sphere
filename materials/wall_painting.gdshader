shader_type spatial;
// Faded pictures that the people of the serpent painted on the walls of their temple,
// one next to the other: the serpent, people under the sun, the temple with its
// boulder, and a bird. On a flat box that hangs on the wall and looks along local +Z.

#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/ornament.gdshaderinc"

uniform vec4 plaster_color : source_color = vec4(0.86, 0.78, 0.6, 1.0);
uniform vec4 stone_color : source_color = vec4(0.66, 0.64, 0.49, 1.0);
uniform vec4 red_color : source_color = vec4(0.72, 0.35, 0.27, 1.0);
uniform vec4 teal_color : source_color = vec4(0.27, 0.54, 0.5, 1.0);
uniform vec4 gold_color : source_color = vec4(0.87, 0.64, 0.27, 1.0);
uniform vec4 dark_color : source_color = vec4(0.34, 0.24, 0.2, 1.0);
/** How much has come off. */
uniform float wear : hint_range(0.0, 1.0) = 0.4;
// Half the size of the panel, and which picture comes first.
instance uniform vec3 half_size = vec3(1.0);
instance uniform int first_picture = 0;

varying vec3 local_position;
varying vec3 local_normal;

float noise(vec2 p) {
	return sin(p.x * 2.1 + sin(p.y * 1.7)) * sin(p.y * 2.6 + sin(p.x * 1.3) * 1.4) * 0.6 + sin(p.x * 5.3 + p.y * 2.0) * sin(p.y * 6.1 - p.x * 1.6) * 0.4;
}

float box(vec2 p, vec2 size) {
	vec2 d = abs(p) - size;
	return max(d.x, d.y);
}

float line(vec2 p, vec2 a, vec2 b) {
	vec2 along = b - a;
	return length(p - a - along * clamp(dot(p - a, along) / dot(along, along), 0.0, 1.0));
}

float person(vec2 p) {
	float d = length(p - vec2(0.0, 0.3)) - 0.09;
	d = min(d, line(p, vec2(0.0, 0.2), vec2(0.0, -0.08)) - 0.055);
	d = min(d, line(vec2(abs(p.x), p.y), vec2(0.0, 0.12), vec2(0.17, 0.34)) - 0.03);
	return min(d, line(vec2(abs(p.x), p.y), vec2(0.0, -0.08), vec2(0.1, -0.32)) - 0.035);
}

// `p` goes from -1 to 1 over the height of the panel.
vec3 paint(vec3 color, vec2 p, int picture, float pixel) {
	if (picture == 0) {
		float wave = p.y - sin(p.x * 5.0) * 0.32;
		float inside = step(abs(p.x), 0.72);
		color = mix(color, teal_color.rgb, fill(abs(wave) * 0.6 - 0.13, pixel) * inside);
		color = mix(color, gold_color.rgb, fill(abs(wave) + abs(fract(p.x * 4.0) - 0.5) * 0.35 - 0.12, pixel) * inside);
		vec2 head = p - vec2(0.72, -0.14);
		color = mix(color, red_color.rgb, fill(abs(head.x + 0.16) * 0.8 + abs(head.y - 0.22) * 0.5 - 0.17, pixel));
		color = mix(color, teal_color.rgb, fill(abs(head.x) * 0.75 + abs(head.y) - 0.21, pixel));
		color = mix(color, dark_color.rgb, fill(length(head - vec2(0.02, 0.05)) - 0.045, pixel));
	} else if (picture == 1) {
		vec2 sun = p - vec2(0.0, 0.42);
		float turn = atan(sun.y, sun.x);
		color = mix(color, red_color.rgb, fill(length(sun) - 0.3 - 0.09 * step(0.0, sin(turn * 12.0)), pixel));
		color = mix(color, gold_color.rgb, fill(length(sun) - 0.23, pixel));
		for (int i = -1; i <= 1; i++) {
			color = mix(color, dark_color.rgb, fill(person(p - vec2(float(i) * 0.5, -0.36 + 0.05 * float(abs(i)))), pixel));
		}
	} else if (picture == 2) {
		float steps = max(abs(p.x) - 0.75 + floor((p.y + 0.62) / 0.25) * 0.16, max(-p.y - 0.62, p.y - 0.38));
		color = mix(color, red_color.rgb, fill(steps, pixel));
		color = mix(color, gold_color.rgb, fill(box(p - vec2(0.0, -0.12), vec2(0.1, 0.5)), pixel));
		color = mix(color, dark_color.rgb, fill(length(p - vec2(0.5, 0.42)) - 0.2, pixel));
		color = mix(color, plaster_color.rgb, fill(abs(length(p - vec2(0.5, 0.42)) - 0.11) - 0.025, pixel));
	} else {
		vec2 side = vec2(abs(p.x), p.y);
		for (int i = 0; i < 3; i++) {
			vec3 feather = i == 0 ? red_color.rgb : (i == 1 ? gold_color.rgb : teal_color.rgb);
			color = mix(color, feather, fill(line(side, vec2(0.12, 0.1 - float(i) * 0.12), vec2(0.72 - float(i) * 0.12, 0.42 - float(i) * 0.24)) - 0.075, pixel));
		}
		color = mix(color, teal_color.rgb, fill(box(p - vec2(0.0, -0.08), vec2(0.14, 0.36)), pixel));
		color = mix(color, gold_color.rgb, fill(abs(p.x) + abs(p.y - 0.34) - 0.2, pixel));
		color = mix(color, dark_color.rgb, fill(length(side - vec2(0.07, 0.36)) - 0.03, pixel));
	}
	return color;
}

void vertex() {
	local_position = VERTEX;
	local_normal = NORMAL;
}

void fragment() {
	float pixel = length(fwidth(local_position)) * 0.7;
	vec3 color = stone_color.rgb;
	if (local_normal.z > 0.5) {
		vec2 at = local_position.xy;
		vec2 size = half_size.xy;
		float edge = min(size.x - abs(at.x), size.y - abs(at.y));
		color = plaster_color.rgb;
		float border = 0.14 * size.y;
		float room = (size.y - border * 1.2) * 1.2;
		float count = max(1.0, round(size.x / size.y));
		float cell_width = 2.0 * (size.x - border * 1.6) / count;
		float along = at.x + size.x - border * 1.6;
		float cell = clamp(floor(along / cell_width), 0.0, count - 1.0);
		vec2 p = vec2(along - (cell + 0.5) * cell_width, at.y) / room;
		color = paint(color, p, int(mod(float(first_picture) + cell, 4.0)), pixel / room);
		// Frame, with a row of little steps.
		color = mix(color, red_color.rgb, fill(edge - border, pixel));
		float rim = size.x - abs(at.x) < size.y - abs(at.y) ? at.y : at.x;
		color = mix(color, gold_color.rgb, fill(max(abs(edge - border * 0.5) - border * 0.22, abs(fract(rim / (border * 1.6)) - 0.5) * border * 1.6 - border * 0.5), pixel));
		// What has faded, and what has come off.
		vec3 world = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec2 place = at * 1.2 + world.y * 0.0 + float(first_picture) * 3.7;
		color = mix(color, plaster_color.rgb, 0.16);
		float gone = noise(place) + noise(place * 2.7) * 0.3;
		color = mix(color, stone_color.rgb, fill((1.0 - wear * 0.9) - gone, pixel * 2.0));
	}
	ALBEDO = color;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
