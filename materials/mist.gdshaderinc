// Things far away fade into the mist of the jungle.
uniform vec3 mist_color : source_color = vec3(0.24, 0.5, 0.44);
uniform float mist_from : hint_range(0.0, 500.0) = 70.0;
uniform float mist_to : hint_range(1.0, 1000.0) = 260.0;
uniform float mist_strength : hint_range(0.0, 1.0) = 0.85;

// Share of mist at a point in view space, in steps like everything else.
float mist_at(vec3 view_position) {
	float share = clamp((length(view_position) - mist_from) / (mist_to - mist_from), 0.0, 1.0);
	return ceil(share * 6.0) / 6.0 * mist_strength;
}
