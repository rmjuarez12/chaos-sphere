shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, depth_draw_never;
// Power that flows along a blade like a drill: a bright rim, and streaks that wind from
// its tip back to the hilt, where it frays.
// UV: x = around, y = from its nose (0) to its tail (1).

uniform vec3 color_rim : source_color = vec3(1.0, 0.85, 1.0);
uniform vec3 color_high : source_color = vec3(0.95, 0.4, 1.0);
uniform vec3 color_low : source_color = vec3(0.5, 0.12, 0.92);
// How fast the streaks run.
uniform float flow = 7.0;
// How far the streaks wind around it, in radians.
uniform float twist = 2.6;
// 0 = gone, 1 = all there.
instance uniform float strength : hint_range(0.0, 1.0) = 1.0;

float hash(vec3 p) {
	p = fract(p * 0.3183 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

// Round its axis without a seam, long along it.
float streaks(vec2 uv) {
	float around = uv.x * TAU + uv.y * twist;
	vec3 at = vec3(cos(around) * 2.2 + 9.0, sin(around) * 2.2 + 9.0, uv.y * 5.0 - TIME * flow + 200.0);
	return noise(at) * 0.65 + noise(at * 2.1) * 0.35;
}

void vertex() {
	// It flickers inward only: nothing it touches is outside of what it can hit.
	float flicker = mix(1.0, smoothstep(0.1, 0.62, streaks(UV)) * 0.42 + 0.58, smoothstep(0.02, 0.3, UV.y));
	VERTEX.xy *= flicker * strength;
}

void fragment() {
	float streak = streaks(UV);
	float rim = 1.0 - abs(dot(normalize(NORMAL), VIEW));
	// Its tail is torn.
	if (streak < smoothstep(0.55, 1.05, UV.y) * 0.9 || strength < 0.02) {
		discard;
	}
	float heat = rim + (streak - 0.45) * 1.9;
	ALBEDO = mix(mix(color_low, color_high, step(0.5, heat)), color_rim, step(0.95, heat));
	// The blade stays visible inside.
	ALPHA = mix(mix(0.28, 0.72, step(0.5, heat)), 0.97, step(0.95, heat));
}
