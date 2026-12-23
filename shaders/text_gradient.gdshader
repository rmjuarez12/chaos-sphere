shader_type canvas_item;
// Colors a Label's white text from top to bottom; shadows in other colors stay as
// they are. top_y and bottom_y are in the label's pixels.

uniform vec4 top_color : source_color = vec4(0.91, 1.0, 0.25, 1.0);
uniform vec4 bottom_color : source_color = vec4(1.0);
uniform float top_y = 0.0;
uniform float bottom_y = 50.0;

varying float label_y;
varying flat float is_text;

void vertex() {
	label_y = VERTEX.y;
	is_text = step(0.99, min(COLOR.r, min(COLOR.g, COLOR.b)));
}

void fragment() {
	vec3 gradient = mix(top_color.rgb, bottom_color.rgb, clamp((label_y - top_y) / (bottom_y - top_y), 0.0, 1.0));
	COLOR.rgb *= mix(vec3(1.0), gradient, is_text);
}
