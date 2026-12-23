@tool
class_name StatPips
extends Control
## A stat as a row of blocks, `value` of them lit.

@export_range(0, 10, 1) var value: int = 3:
	set(new_value):
		value = new_value
		queue_redraw()
@export_range(1, 10, 1) var max_value: int = 5:
	set(new_value):
		max_value = new_value
		queue_redraw()
@export var lit_color: Color = Color("ffe05a")
@export var unlit_color: Color = Color("16264f")
@export var ink_color: Color = Color("0d1229")
@export_range(0.0, 20.0, 0.5, "suffix:px") var gap: float = 5.0
@export_range(0.0, 20.0, 0.5, "suffix:px") var slant: float = 0.0


func _ready() -> void:
	resized.connect(queue_redraw)


func _draw() -> void:
	var width: float = (size.x - slant - gap * (max_value - 1)) / max_value
	for i in max_value:
		var x: float = i * (width + gap)
		var points := PackedVector2Array([
			Vector2(x + slant, 0.0), Vector2(x + slant + width, 0.0), Vector2(x + width, size.y), Vector2(x, size.y),
		])
		var color: Color = lit_color if i < value else unlit_color
		draw_polygon(points, PackedColorArray([color.lightened(0.2), color.lightened(0.2), color.darkened(0.2), color.darkened(0.2)]))
		points.append(points[0])
		draw_polyline(points, ink_color, 2.0, true)
