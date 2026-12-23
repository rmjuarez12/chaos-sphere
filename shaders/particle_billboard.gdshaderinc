// Shared by the cartoon particles: a quad that faces the camera, keeps the
// particle's scale and turns by its rotation (INSTANCE_CUSTOM.x), like
// StandardMaterial3D's "Particle Billboard". Plus the hard-edged drawing with
// an ink line that they all have in common.

uniform vec4 ink_color : source_color = vec4(0.05, 0.05, 0.13, 1.0);
// Thickness of the ink line as a share of the particle's size.
uniform float ink_width : hint_range(0.0, 0.5) = 0.1;

mat4 get_billboard(mat4 model, mat4 view, mat4 inv_view, float angle) {
	mat4 face_camera = mat4(normalize(inv_view[0]), normalize(inv_view[1]), normalize(inv_view[2]), model[3]);
	face_camera = face_camera * mat4(vec4(cos(angle), -sin(angle), 0.0, 0.0),
		vec4(sin(angle), cos(angle), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	return view * face_camera * mat4(vec4(length(model[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(model[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(model[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}

// 1 inside a shape (signed distance below 0), 0 outside, one soft pixel between.
float inside(float signed_distance) {
	return clamp(0.5 - signed_distance / max(fwidth(signed_distance), 0.0001), 0.0, 1.0);
}

// Clip position as if this much closer to the camera (m), but drawn in the same
// place, so the floor doesn't cut off a particle that touches it.
vec4 pull_forward(mat4 projection, vec4 view_position, float amount) {
	vec4 clip = projection * view_position;
	vec4 closer = projection * (view_position + vec4(0.0, 0.0, amount, 0.0));
	clip.z = closer.z / closer.w * clip.w;
	return clip;
}
