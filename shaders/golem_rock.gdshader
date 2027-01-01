shader_type spatial;

#include "res://shaders/cel.gdshaderinc"
#include "res://shaders/golem_rock.gdshaderinc"
#include "res://shaders/golem_window.gdshaderinc"

varying vec3 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	if (is_in_window(VERTEX, VIEW_MATRIX)) {
		discard;
	}
	vec3 color;
	vec3 glow;
	paint_rock(at, color, glow);
	ALBEDO = color;
	EMISSION = glow;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	AO = ambient_share;
}
