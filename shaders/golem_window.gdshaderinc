// A hole to see the ball through, for what gets between it and the camera.

// Where the ball is (world), and how far around it the hole goes. 0 = none.
instance uniform vec4 window = vec4(0.0);

bool is_in_window(vec3 view_place, mat4 view) {
	if (window.w <= 0.0) {
		return false;
	}
	vec3 ball = (view * vec4(window.xyz, 1.0)).xyz;
	float share = dot(view_place, ball) / dot(ball, ball);
	return share < 0.95 && length(view_place - ball * share) < window.w * share;
}
