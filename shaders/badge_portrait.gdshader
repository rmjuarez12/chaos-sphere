shader_type canvas_item;
// Somebody in a round frame: the lower part is cut off by the circle, the head can look
// out over the rim.

// Both in the picture's own measure, 0 to 1.
uniform vec2 middle = vec2(0.5, 0.6);
uniform float radius = 0.4;

void fragment() {
	float outside = length(UV - middle) - radius;
	float inside = 1.0 - smoothstep(-fwidth(outside), 0.0, outside);
	COLOR.a *= UV.y > middle.y ? inside : 1.0;
}
