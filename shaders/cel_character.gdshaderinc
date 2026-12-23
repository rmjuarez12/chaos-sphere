// Cel-shaded surface with a texture, a colour or both, for character models. The shader that
// includes it sets TEXTURE_FILTER. Models don't receive shadows: their own
// left dark patches on them.

render_mode shadows_disabled;

#include "res://shaders/cel.gdshaderinc"

uniform vec4 color : source_color = vec4(1.0);
// White if there is none.
uniform sampler2D albedo_texture : source_color, TEXTURE_FILTER;

void fragment() {
	ALBEDO = color.rgb * texture(albedo_texture, UV).rgb;
	ROUGHNESS = 0.0;  // tells ink_outline.gdshader to draw only the outer line
	SPECULAR = 0.0;
	AO = ambient_share;
}
