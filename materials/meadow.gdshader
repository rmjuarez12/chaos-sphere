shader_type spatial;
// Grass outside of the Chaos Ball: soft patches of light and dark green with little
// tufts and flowers, fading into the morning haze.

#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/ornament.gdshaderinc"

uniform vec4 grass_color : source_color = vec4(0.42, 0.72, 0.3, 1.0);
uniform vec4 light_color : source_color = vec4(0.58, 0.82, 0.36, 1.0);
uniform vec4 deep_color : source_color = vec4(0.27, 0.56, 0.29, 1.0);
uniform vec4 haze_color : source_color = vec4(1.0, 0.83, 0.68, 1.0);
uniform float haze_from : hint_range(0.0, 1000.0) = 60.0;
uniform float haze_to : hint_range(1.0, 2000.0) = 420.0;
uniform float patch_size : hint_range(0.5, 50.0) = 7.0;

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float random(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(random(cell), random(cell + vec2(1.0, 0.0)), f.x),
		mix(random(cell + vec2(0.0, 1.0)), random(cell + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 p = world_position.xz / patch_size;
	float pixel = length(fwidth(p)) * 1.5;
	float tone = noise(p) * 0.65 + noise(p * 2.3 + 7.0) * 0.35;
	vec3 color = mix(grass_color.rgb, light_color.rgb, fill(0.56 - tone, pixel));
	color = mix(color, deep_color.rgb, fill(tone - 0.32, pixel) * 0.7);
	// Tufts: three short blades each.
	vec2 q = world_position.xz * 1.5;
	float small = length(fwidth(q)) * 0.7;
	vec2 cell = floor(q);
	vec2 at = fract(q) - 0.5 - (vec2(random(cell), random(cell + 3.0)) - 0.5) * 0.5;
	float tuft = 1.0;
	for (float i = -1.0; i <= 1.0; i++) {
		vec2 b = at - vec2(i * 0.07, 0.0);
		b.x += i * 0.4 * b.y;
		tuft = min(tuft, max(abs(b.x) - 0.018 - 0.1 * (b.y + 0.12) * 0.25, abs(b.y) - 0.1));
	}
	float detail = (1.0 - smoothstep(0.04, 0.14, small)) * step(0.45, random(cell + 9.0));
	color = mix(color, deep_color.rgb, fill(tuft, small) * detail);
	// Flowers with five petals, in groups.
	vec2 f = world_position.xz * 1.15 + 20.0;
	float tiny = length(fwidth(f)) * 0.7;
	vec2 bed = floor(f);
	vec2 bloom = fract(f) - 0.5 - (vec2(random(bed + 5.0), random(bed + 8.0)) - 0.5) * 0.6;
	float petals = length(bloom) - 0.115 * (0.72 + 0.28 * cos(atan(bloom.y, bloom.x) * 5.0 + random(bed) * 6.0));
	float grows = step(random(bed + 1.0), 0.75 * smoothstep(0.45, 0.65, noise(world_position.xz / 4.5 + 31.0)));
	float pick = random(bed + 2.0);
	vec3 petal_color = pick < 0.4 ? vec3(1.0) : (pick < 0.7 ? vec3(1.0, 0.45, 0.55) : vec3(0.52, 0.38, 0.95));
	float seen = grows * (1.0 - smoothstep(0.1, 0.4, tiny));
	color = mix(color, deep_color.rgb, fill(petals - 0.025, tiny) * seen);
	color = mix(color, petal_color, fill(petals, tiny) * seen);
	color = mix(color, vec3(1.0, 0.75, 0.15), fill(length(bloom) - 0.035, tiny) * seen);
	float haze = smoothstep(haze_from, haze_to, length(VERTEX));
	ALBEDO = color * (1.0 - haze);
	EMISSION = haze_color.rgb * haze;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
