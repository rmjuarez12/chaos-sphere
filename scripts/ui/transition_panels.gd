class_name TransitionPanels
extends Control
## Draws the slanted panels of ScreenTransition. They fill the screen one after
## another from left to right, and empty it in the same direction.

@export_range(1, 20, 1) var panel_count: int = 6
## How far the top of a panel's edge leans to the right of its bottom, per unit of height.
@export_range(-1.0, 1.0, 0.05) var slant: float = 0.35
## 0 = all panels move at once, 1 = strictly one after another.
@export_range(0.0, 1.0, 0.05) var stagger: float = 0.6
@export var panel_color: Color = Color(0.02, 0.02, 0.025)
## Every other panel, so they can be told apart.
@export var panel_color_2: Color = Color(0.045, 0.05, 0.055)
@export var edge_color: Color = Color(0.2, 0.85, 0.45)
@export_range(0.0, 100.0, 1.0, "suffix:px") var edge_width: float = 10.0

var _progress: float = 0.0
var _is_uncovering: bool = false


## 0 = clear, 1 = fully covered.
func show_cover(progress: float) -> void:
	_is_uncovering = false
	_progress = progress
	queue_redraw()


## 0 = fully covered, 1 = clear.
func show_uncover(progress: float) -> void:
	_is_uncovering = true
	_progress = progress
	queue_redraw()


func _draw() -> void:
	var lean: float = size.y * slant
	var left: float = minf(0.0, -lean)
	var width: float = (size.x + absf(lean)) / panel_count
	var delay: float = stagger / maxf(panel_count - 1, 1)
	for i: int in panel_count:
		var own: float = clampf((_progress - delay * i) / (1.0 - stagger + 0.001), 0.0, 1.0)
		if stagger >= 1.0:
			own = clampf(_progress * panel_count - i, 0.0, 1.0)
		own = smoothstep(0.0, 1.0, own)
		var start: float = left + width * i
		var end: float = start + width
		var edge: float = lerpf(start, end, own)
		var color: Color = panel_color if i % 2 == 0 else panel_color_2
		# One pixel wider than their slots, so no gaps show between them.
		if _is_uncovering:
			if own < 1.0:
				_draw_slanted(edge, end + 1.0, lean, color)
		elif own > 0.0:
			_draw_slanted(start, edge + 1.0, lean, color)
		if own > 0.0 and own < 1.0:
			_draw_slanted(edge - edge_width * 0.5, edge + edge_width * 0.5, lean, edge_color)


## `from` and `to` are measured along the bottom of the screen.
func _draw_slanted(from: float, to: float, lean: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		Vector2(from, size.y), Vector2(from + lean, 0.0),
		Vector2(to + lean, 0.0), Vector2(to, size.y)]), color)
