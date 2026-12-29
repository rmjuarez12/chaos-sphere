shader_type spatial;
render_mode unshaded, cull_back, blend_mix, depth_draw_never, shadows_disabled;
// See-through barrier in a gate. Open: a portal swirling inward, come on in.
// Locked: a lattice with a padlock, collect the coins first.
// Made for a thin box that faces along Z.

#include "res://shaders/ornament.gdshaderinc"

uniform vec4 color : source_color = vec4(0.3, 0.9, 1.0, 0.35);
uniform vec4 bright_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform bool locked = false;
uniform float swirl_speed : hint_range(0.0, 4.0) = 0.7;
// Half the size of the box.
instance uniform vec3 half_size = vec3(1.35, 1.15, 0.025);
// Off for the parts next to a gate: one padlock is enough, and they're fainter.
instance uniform bool has_padlock = true;

varying vec3 local_position;
varying vec3 local_normal;

void vertex() {
	local_position = VERTEX;
	local_normal = NORMAL;
}

float padlock(vec2 p, float size) {
	vec2 body = abs(p + vec2(0.0, size * 0.35)) - vec2(size * 0.62, size * 0.5);
	float shape = length(max(body, 0.0)) + min(max(body.x, body.y), 0.0) - size * 0.08;
	vec2 bow = p - vec2(0.0, size * 0.3);
	float ring = abs(length(vec2(bow.x, max(bow.y, 0.0))) - size * 0.4) - size * 0.1;
	shape = min(shape, max(ring, -bow.y - size * 0.2));
	float keyhole = min(length(p + vec2(0.0, size * 0.27)) - size * 0.13,
		max(abs(p.x) - size * 0.06, abs(p.y + size * 0.45) - size * 0.2));
	return max(shape, -keyhole);
}

void fragment() {
	vec3 look = color.rgb;
	float alpha = color.a;
	if (abs(local_normal.z) > 0.5) {
		vec2 p = local_position.xy;
		float pixel = length(fwidth(p)) * 0.7;
		if (locked) {
			vec2 lattice = abs(fract(vec2(p.x + p.y, p.x - p.y) * 1.2) - 0.5) / 1.2 * 0.7071;
			float bars = fill(min(lattice.x, lattice.y) - 0.025, pixel);
			alpha = mix(alpha, 0.6, bars);
			if (has_padlock) {
				float size = min(half_size.x, half_size.y) * 0.4;
				float lock = padlock(p, size);
				look = mix(look, look * 0.35, fill(lock - size * 0.12, pixel));
				alpha = mix(alpha, 0.85, fill(lock - size * 0.12, pixel));
				float mark = fill(lock, pixel);
				look = mix(look, bright_color.rgb, mark);
				alpha = mix(alpha, 1.0, mark);
			}
		} else {
			float r = length(p);
			// Two arms; the whole number keeps them unbroken all the way around.
			float swirl = fract(r * 1.1 + atan(p.y, p.x) / TAU * 2.0 + TIME * swirl_speed);
			float width = mix(0.5, 0.22, clamp(r / max(half_size.x, half_size.y), 0.0, 1.0));
			float arm = fill((abs(swirl - 0.5) - width * 0.5) / 1.1, pixel);
			look = mix(look, bright_color.rgb, arm * 0.35);
			alpha = mix(alpha, 0.85, arm);
			float core = fill(r - 0.16 - 0.03 * sin(TIME * 4.0), pixel);
			look = mix(look, bright_color.rgb, core);
			alpha = mix(alpha, 0.95, core);
		}
		vec2 to_border = half_size.xy - abs(p);
		float border = fill(min(to_border.x, to_border.y) - 0.06, pixel);
		look = mix(look, mix(color.rgb, bright_color.rgb, 0.5), border);
		alpha = mix(alpha, 0.9, border);
		if (!has_padlock) {
			alpha *= 0.45;
		}
	}
	ALBEDO = look;
	ALPHA = alpha;
}
