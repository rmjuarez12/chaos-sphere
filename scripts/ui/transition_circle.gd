class_name TransitionCircle
extends ColorRect
## The circle of ScreenTransition: closes on the middle of the screen and opens
## from there again. Drawn by circle_wipe.gdshader.

@export var cover_color: Color = Color(0.02, 0.02, 0.025)
@export var rim_color: Color = Color(0.2, 0.85, 0.45)
@export_range(0.0, 100.0, 1.0, "suffix:px") var rim_width: float = 10.0


## 0 = clear, 1 = fully covered.
func show_cover(progress: float) -> void:
	_set_openness(1.0 - progress)


## 0 = fully covered, 1 = clear.
func show_uncover(progress: float) -> void:
	_set_openness(progress)


func _set_openness(openness: float) -> void:
	var circle := material as ShaderMaterial
	# Closed: the rim is gone too. Open: past the corners of the screen.
	var closed_radius: float = -rim_width - 2.0
	var open_radius: float = size.length() * 0.5 + 2.0
	circle.set_shader_parameter(&"radius", lerpf(closed_radius, open_radius, smoothstep(0.0, 1.0, openness)))
	circle.set_shader_parameter(&"screen_size", size)
	circle.set_shader_parameter(&"cover_color", cover_color)
	circle.set_shader_parameter(&"rim_color", rim_color)
	circle.set_shader_parameter(&"rim_width", rim_width)
