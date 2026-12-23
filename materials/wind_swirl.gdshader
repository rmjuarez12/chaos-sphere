shader_type spatial;
// Drawn gusts winding up around the ball, on an open cylinder. `strength`
// brings them in and out by making them thicker or thinner.
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_back;

#include "res://materials/wind_swirl.gdshaderinc"
