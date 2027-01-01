shader_type spatial;
// A character's head: plain skin with one of the faces of a picture on it. Models pick
// the face with the instance parameter (see CharacterModel.Face).

render_mode shadows_disabled;

#include "res://shaders/cel.gdshaderinc"

uniform sampler2D faces : source_color, filter_linear_mipmap, repeat_disable;
// Faces next to each other and above each other.
uniform ivec2 faces_grid = ivec2(4, 6);

instance uniform int expression : hint_range(0, 31) = 0;

void fragment() {
	ivec2 cell = ivec2(expression % faces_grid.x, expression / faces_grid.x);
	ALBEDO = texture(faces, (vec2(cell) + UV) / vec2(faces_grid)).rgb;
	ROUGHNESS = 0.0;  // tells ink_outline.gdshader to draw only the outer line
	SPECULAR = 0.0;
	AO = ambient_share;
}
