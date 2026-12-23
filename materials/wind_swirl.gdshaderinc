uniform vec4 color : source_color = vec4(0.72, 1.0, 0.9, 1.0);
uniform vec4 ink_color : source_color = vec4(0.05, 0.05, 0.13, 1.0);
uniform float strength : hint_range(0.0, 1.0) = 1.0;
// Gusts side by side around the ball, and how much each winds around it.
uniform float gusts : hint_range(1.0, 8.0, 1.0) = 3.0;
uniform float winding : hint_range(0.0, 4.0) = 1.0;
uniform float turn_speed = 1.6;
uniform float climb_speed = 1.5;
// Shares of the gap between two gusts.
uniform float gust_width : hint_range(0.0, 0.5) = 0.06;
uniform float ink_width : hint_range(0.0, 0.2) = 0.02;

float inside(float signed_distance) {
	return clamp(0.5 - signed_distance / max(fwidth(signed_distance), 0.0001), 0.0, 1.0);
}

void fragment() {
	float height = 1.0 - UV.y;
	// Lanes that wind up around the cylinder; each gust is a dash in its lane.
	float lane = UV.x * gusts + height * winding * gusts - TIME * turn_speed;
	float number = floor(lane);
	float from_middle = abs(fract(lane) - 0.5);
	float along = fract(height * 1.2 - TIME * climb_speed + fract(sin(mod(number, gusts) * 12.99) * 43.75));
	// Thick at the front, thin at the tail, and gone at both ends of the cylinder.
	float taper = smoothstep(0.0, 0.75, along) * (1.0 - smoothstep(0.8, 1.0, along));
	taper *= smoothstep(0.0, 0.2, height) * (1.0 - smoothstep(0.75, 1.0, height));
	float half_width = (gust_width + ink_width) * taper * strength;
	float d = from_middle - half_width;
	ALBEDO = mix(ink_color.rgb, color.rgb, inside(d + ink_width * taper * strength));
	ALPHA = inside(d) * step(0.01, half_width);
}
