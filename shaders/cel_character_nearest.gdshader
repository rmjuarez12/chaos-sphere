shader_type spatial;
// For low-resolution textures, which smooth filtering would blur.

#define TEXTURE_FILTER filter_nearest_mipmap
#include "res://shaders/cel_character.gdshaderinc"
