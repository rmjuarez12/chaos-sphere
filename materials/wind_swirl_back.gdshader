shader_type spatial;
// The far side of wind_swirl.gdshader, drawn before the ball so it stays behind.
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_front;

#include "res://materials/wind_swirl.gdshaderinc"
