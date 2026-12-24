shader_type sky;
// Cartoon sky for the stages: flat bands of colour, a sun or moon with hard
// halos, drifting clouds, and a sea of clouds below, since the stages float.
// There can also be giant gears turning in the distance, or snowy mountains.
// Every stage has its own colours in resources/skies.

group_uniforms sky;
uniform vec3 top_color : source_color = vec3(0.1, 0.38, 0.85);
uniform vec3 horizon_color : source_color = vec3(0.62, 0.88, 1.0);
uniform float bands : hint_range(2.0, 16.0, 1.0) = 6.0;

group_uniforms clouds;
uniform vec3 cloud_color : source_color = vec3(1.0);
uniform vec3 cloud_shade : source_color = vec3(0.7, 0.84, 0.98);
// Share of the spots in the sky that have a cloud.
uniform float cloud_amount : hint_range(0.0, 1.0) = 0.45;
// The sea of clouds, from the horizon to straight below.
uniform vec3 sea_far_color : source_color = vec3(0.86, 0.95, 1.0);
uniform vec3 sea_near_color : source_color = vec3(0.25, 0.5, 0.85);
// How much brighter the top edge of each row is.
uniform float sea_rim : hint_range(0.0, 1.0) = 0.35;
uniform float drift_speed : hint_range(0.0, 5.0) = 1.0;

group_uniforms sun_or_moon;
uniform vec3 disc_color : source_color = vec3(1.0, 0.97, 0.8);
uniform vec3 halo_color : source_color = vec3(1.0, 0.95, 0.7);
uniform float halo_strength : hint_range(0.0, 1.0) = 0.25;
// Radius in degrees; 0 = none.
uniform float disc_size : hint_range(0.0, 40.0) = 5.0;
// Degrees to the right of the stages' forward direction, and above the horizon.
uniform float disc_turn : hint_range(-180.0, 180.0) = 25.0;
uniform float disc_height : hint_range(-10.0, 90.0) = 30.0;
// 0 = full, higher = a thinner crescent.
uniform float crescent : hint_range(0.0, 1.0) = 0.0;

group_uniforms stars;
uniform vec3 star_color : source_color = vec3(1.0);
uniform float star_amount : hint_range(0.0, 1.0) = 0.0;

group_uniforms northern_lights;
uniform vec3 aurora_low_color : source_color = vec3(0.35, 1.0, 0.7);
uniform vec3 aurora_high_color : source_color = vec3(0.6, 0.45, 1.0);
uniform float aurora_strength : hint_range(0.0, 1.0) = 0.0;
// How high the lower curtain hangs above the horizon, in degrees.
uniform float aurora_height : hint_range(0.0, 60.0) = 15.0;
group_uniforms gears;
uniform vec3 gear_color : source_color = vec3(1.0);
uniform float gear_strength : hint_range(0.0, 1.0) = 0.0;
uniform float gear_speed : hint_range(-2.0, 2.0) = 0.3;
// Where their middle is, in degrees to the right of forward.
uniform float gear_turn : hint_range(-180.0, 180.0) = 0.0;

group_uniforms mountains;
uniform vec3 mountain_color : source_color = vec3(0.45, 0.55, 0.8);
uniform vec3 mountain_snow : source_color = vec3(1.0);
// How high they reach above the horizon, in degrees; 0 = none.
uniform float mountain_height : hint_range(0.0, 60.0) = 0.0;

group_uniforms fog;
// Lies over the whole sky, so that the platforms stand out in front of it: keep
// it darker and duller than they are.
uniform vec3 fog_color : source_color = vec3(0.35, 0.5, 0.7);
// From the horizon down, where the stage is, and straight up.
uniform float fog_low : hint_range(0.0, 1.0) = 0.55;
uniform float fog_high : hint_range(0.0, 1.0) = 0.25;
// Drifting banks that make it thicker and thinner.
uniform float fog_banks : hint_range(0.0, 0.5) = 0.12;

const int SEA_ROWS = 8;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// 1 where `amount` is above 0, with an edge about one pixel wide.
float over(float amount, float pixel) {
	return clamp(amount / pixel + 0.5, 0.0, 1.0);
}

// Soft noise that closes on itself after `count` cells along x.
float mist(vec2 p, float count) {
	vec2 cell = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	float left = mod(cell.x, count);
	float right = mod(cell.x + 1.0, count);
	return mix(mix(hash(vec2(left, cell.y)), hash(vec2(right, cell.y)), f.x),
		mix(hash(vec2(left, cell.y + 1.0)), hash(vec2(right, cell.y + 1.0)), f.x), f.y);
}

// Height of a row of round puffs, in puff widths. `x` counts puffs along the
// row, which closes on itself after `count` of them.
float puffs(float x, float count, float seed) {
	float cell = floor(x);
	float height = 0.0;
	for (float i = -1.0; i <= 1.0; i++) {
		float number = mod(cell + i, count);
		float radius = mix(0.66, 0.86, hash(vec2(number, seed)));
		float away = x - (cell + i + 0.5) - (hash(vec2(number, seed + 5.0)) - 0.5) * 0.3;
		height = max(height, sqrt(max(radius * radius - away * away, 0.0)) + 0.35 * hash(vec2(number, seed + 9.0)));
	}
	return height;
}

// Distance into a cloud with a flat bottom (below 0 = outside).
float cloud(vec2 p, float seed) {
	float d = 0.3 - length(p - vec2(0.0, 0.1));
	d = max(d, 0.2 - length(p - vec2(-0.32, 0.0)));
	d = max(d, 0.22 - length(p - vec2(0.3, 0.02)));
	d = max(d, 0.17 - length(p - vec2(mix(-0.2, 0.2, seed), 0.26)));
	return min(d, p.y + 0.1);
}

vec2 rotate(vec2 p, float angle) {
	return vec2(p.x * cos(angle) - p.y * sin(angle), p.x * sin(angle) + p.y * cos(angle));
}

// Position around a direction, in radians: x to the right, y up.
vec2 around(vec3 eye, float turn_degrees, float height_degrees) {
	float side = radians(turn_degrees);
	float height = radians(height_degrees);
	vec3 toward = vec3(sin(side) * cos(height), sin(height), -cos(side) * cos(height));
	vec3 right = vec3(cos(side), 0.0, sin(side));
	vec3 above = cross(right, toward);
	vec2 flat_position = vec2(dot(eye, right), dot(eye, above));
	float away = acos(clamp(dot(eye, toward), -1.0, 1.0));
	return flat_position / max(length(flat_position), 0.00001) * away;
}

float gear(vec2 p, float radius, float teeth, float angle, float pixel) {
	p = rotate(p, angle);
	float away = length(p);
	float turn = atan(p.y, p.x) / TAU + 0.5;
	float tooth = clamp((abs(fract(turn * teeth) - 0.5) - 0.25) * 9.0, -0.5, 0.5);
	float shape = over(radius * (0.95 + tooth * 0.12) - away, pixel);
	// Open between the rim and the hub, except for the spokes.
	float spoke = (abs(fract(turn * 6.0) - 0.5) / 6.0) * TAU * away;
	float opening = min(min(radius * 0.74 - away, away - radius * 0.32), spoke - radius * 0.06);
	shape *= 1.0 - over(opening, pixel);
	return shape * (1.0 - over(radius * 0.14 - away, pixel));
}

// Height of a jagged ridge, 0 to 1. `x` counts peaks along it; it closes on
// itself after `count` of them.
float ridge(float x, float count, float seed) {
	float height = 0.0;
	float cell = floor(x);
	for (float i = -1.0; i <= 1.0; i++) {
		float number = mod(cell + i, count);
		float top = mix(0.5, 1.0, hash(vec2(number, seed)));
		float away = abs(x - (cell + i + 0.5) - (hash(vec2(number, seed + 3.0)) - 0.5) * 0.5);
		height = max(height, top - away * mix(0.75, 1.1, hash(vec2(number, seed + 7.0))));
	}
	return height;
}

void sky() {
	float elevation = asin(clamp(EYEDIR.y, -1.0, 1.0));
	float turn = atan(EYEDIR.x, -EYEDIR.z) / TAU + 0.5;
	float up = clamp(elevation / (PI * 0.5), 0.0, 1.0);
	// The steps lie closer together near the horizon.
	float band = floor(sqrt(up) * bands) / (bands - 1.0);
	vec3 color = mix(horizon_color, top_color, min(band, 1.0));

	if (AT_CUBEMAP_PASS) {
		COLOR = elevation < 0.0 ? sea_near_color : color;  // reflections need no detail
	} else {
		float pixel = max(fwidth(elevation), 0.0001) * 1.2;
		float time = TIME * drift_speed;

		if (star_amount > 0.0 && elevation > 0.0) {
			vec2 at = vec2(turn * 72.0, elevation * 11.0);
			vec2 cell = floor(at);
			float chance = hash(cell);
			vec2 p = fract(at) - 0.5 - (vec2(hash(cell + 3.1), hash(cell + 7.7)) - 0.5) * 0.6;
			p.x *= cos(elevation);
			// Four points: the sides of the shape bend inward.
			float size = mix(0.06, 0.2, pow(hash(cell + 1.7), 3.0)) * (0.8 + 0.2 * sin(TIME * 2.0 + chance * 90.0));
			float reach = pow(pow(abs(p.x), 0.6) + pow(abs(p.y), 0.6), 1.0 / 0.6);
			color = mix(color, star_color, over(size - reach, pixel * 11.0) * step(chance, star_amount * 0.5));
		}

		if (aurora_strength > 0.0 && elevation > 0.0) {
			// Two curtains, wavy at the bottom and fading upward in steps.
			for (float row = 0.0; row < 2.0; row++) {
				float bottom = radians(aurora_height) + row * 0.2 + 0.07 * sin(turn * TAU * (2.0 + row) + time * 0.12 + row * 2.0)
					+ 0.03 * sin(turn * TAU * 7.0 - time * 0.17);
				float tall = 0.12 + 0.24 * mist(vec2(turn * 60.0 + time * 0.1, row * 7.0 + time * 0.08), 60.0);
				float share = (elevation - bottom) / tall;
				float glow = ceil((1.0 - share) * 4.0) / 4.0 * over(elevation - bottom, pixel) * step(share, 1.0);
				glow *= smoothstep(0.25, 0.6, mist(vec2(turn * 6.0 - time * 0.02, row * 5.0 + 3.0), 6.0));
				color = mix(color, mix(aurora_low_color, aurora_high_color, clamp(share, 0.0, 1.0)), glow * aurora_strength);
			}
		}

		if (gear_strength > 0.0) {
			float angle = TIME * gear_speed * 0.2;
			float gears = gear(around(EYEDIR, gear_turn - 24.0, 7.0), 0.34, 22.0, angle, pixel);
			gears = max(gears, gear(around(EYEDIR, gear_turn + 13.0, 15.0), 0.255, 16.0, -angle * 1.375 + 0.1, pixel));
			gears = max(gears, gear(around(EYEDIR, gear_turn + 42.0, 4.0), 0.28, 18.0, angle * 1.2, pixel));
			gears = max(gears, gear(around(EYEDIR, gear_turn + 165.0, 10.0), 0.42, 26.0, -angle, pixel));
			color = mix(color, gear_color, gears * gear_strength);
		}

		if (disc_size > 0.0) {
			float side = radians(disc_turn);
			float height = radians(disc_height);
			vec3 toward = vec3(sin(side) * cos(height), sin(height), -cos(side) * cos(height));
			float away = acos(clamp(dot(EYEDIR, toward), -1.0, 1.0));
			float radius = radians(disc_size);
			color = mix(color, halo_color, over(radius * 2.6 - away, pixel) * halo_strength * 0.5);
			color = mix(color, halo_color, over(radius * 1.7 - away, pixel) * halo_strength);
			vec3 right = normalize(cross(toward, vec3(0.0, 1.0, 0.0)));
			vec3 bite = normalize(toward + (right * 0.8 + vec3(0.0, 0.5, 0.0)) * radius * mix(2.2, 0.35, crescent));
			float disc = over(radius - away, pixel);
			if (crescent > 0.0) {
				disc *= 1.0 - over(radius - acos(clamp(dot(EYEDIR, bite), -1.0, 1.0)), pixel);
			}
			color = mix(color, disc_color, disc);
		}

		// Clouds in the sky: two rows, the higher one with smaller clouds.
		for (float row = 0.0; row < 2.0; row++) {
			float count = 9.0 + row * 4.0;
			float x = turn * count + time * 0.004 * (1.0 + row) + row * 0.37;
			float number = mod(floor(x), count);
			float chance = hash(vec2(number, 21.0 + row));
			float scale = count / TAU;  // puffs are as wide as they are high
			float middle = 0.2 + row * 0.26 + 0.12 * hash(vec2(number, 31.0 + row));
			vec2 p = vec2((fract(x) - 0.5) * cos(middle), (elevation - middle) * scale);
			p *= mix(1.25, 1.9, hash(vec2(number, 41.0 + row)));
			float d = cloud(p, chance);
			float lit = over(cloud(p + vec2(0.05, -0.09), chance), pixel * scale * 1.5);
			color = mix(color, mix(cloud_shade, cloud_color, lit),
				over(d, pixel * scale * 1.5) * step(chance, cloud_amount));
		}

		if (mountain_height > 0.0) {
			// Two ranges, the far one paler.
			for (float row = 0.0; row < 2.0; row++) {
				float count = 15.0 - row * 4.0;
				float x = turn * count + row * 0.4;
				float tall = radians(mountain_height) * (1.0 - row * 0.3);
				float top = ridge(x, count, 61.0 + row * 17.0) * tall;
				float into = top - elevation;
				float zigzag = abs(fract(x * 5.0) - 0.5) * 0.16 + abs(fract(x * 11.0 + 0.3) - 0.5) * 0.07;
				float snow = over(tall * (0.2 + zigzag) - into, pixel) * step(tall * 0.4, top);
				// The side away from the light is darker.
				float is_shaded = step(ridge(x + 0.02, count, 61.0 + row * 17.0), ridge(x, count, 61.0 + row * 17.0));
				vec3 rock = mix(mountain_color, horizon_color, 0.45 - row * 0.45) * (1.0 - is_shaded * 0.14);
				vec3 cap = mountain_snow * (1.0 - is_shaded * 0.1);
				color = mix(color, mix(rock, cap, snow), over(into, pixel));
			}
		}

		// The sea of clouds: rows of puffs, larger the further down they are.
		for (int i = 0; i < SEA_ROWS; i++) {
			float share = float(i) / float(SEA_ROWS - 1);
			float count = floor(mix(46.0, 9.0, sqrt(share)));
			float width = TAU / count;
			float base = mix(-0.02, -1.2, pow(share, 1.2));
			float x = turn * count + time * mix(0.012, 0.03, share) * (mod(float(i), 2.0) * 2.0 - 1.0);
			float into = base + puffs(x, count, float(i) * 13.0) * width * 0.42 - elevation;
			vec3 row_color = mix(sea_far_color, sea_near_color, share);
			vec3 rim_color = mix(row_color, cloud_color, sea_rim * (1.0 - share * 0.6));
			row_color = mix(rim_color, row_color, over(into - width * 0.11, pixel));
			color = mix(color, row_color, over(into, pixel));
		}
		float fog = mix(fog_low, fog_high, smoothstep(0.05, 0.7, elevation));
		float banks = mist(vec2(turn * 9.0 + time * 0.012, elevation * 5.0), 9.0) * 0.6
			+ mist(vec2(turn * 21.0 - time * 0.02, elevation * 11.0 + 7.0), 21.0) * 0.4;
		fog += (banks - 0.5) * 2.0 * fog_banks;
		COLOR = mix(color, fog_color, clamp(fog, 0.0, 1.0));
	}
}
