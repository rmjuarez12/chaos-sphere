// Lumps in the snow: 0 to 1, about one every metre.
float snow_hash(vec2 at) {
	return fract(sin(dot(at, vec2(127.1, 311.7))) * 43758.5453);
}

float snow_noise(vec2 at) {
	vec2 cell = floor(at);
	vec2 inside = fract(at);
	inside = inside * inside * (3.0 - 2.0 * inside);
	return mix(mix(snow_hash(cell), snow_hash(cell + vec2(1.0, 0.0)), inside.x),
		mix(snow_hash(cell + vec2(0.0, 1.0)), snow_hash(cell + vec2(1.0, 1.0)), inside.x), inside.y);
}
