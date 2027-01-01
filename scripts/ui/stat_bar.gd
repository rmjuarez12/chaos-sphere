@tool
class_name StatBar
extends Control
## A stat as a row of slanted cells that fill up to `value`, flowing there from what was
## shown before.

@export_range(0, 10, 1) var value: int = 3:
	set(new_value):
		value = new_value
		_fill(float(value))
@export_range(1, 10, 1) var max_value: int = 5:
	set(new_value):
		max_value = new_value
		queue_redraw()
@export var lit_color: Color = Color("ffe05a"):
	set(new_color):
		lit_color = new_color
		queue_redraw()
@export var unlit_color: Color = Color("16264f")
@export var ink_color: Color = Color("0d1229")
@export_range(0.0, 20.0, 0.5, "suffix:px") var gap: float = 4.0
@export_range(0.0, 20.0, 0.5, "suffix:px") var slant: float = 7.0
## For the whole way from empty to full.
@export_range(0.05, 3.0, 0.05, "suffix:s") var fill_duration: float = 0.7

## How far it is filled right now.
var filled: float = 0.0

var _tween: Tween


func _ready() -> void:
	resized.connect(queue_redraw)
	if Engine.is_editor_hint():
		_fill(float(value))


## Goes to `new_value` after `delay`.
func flow_to(new_value: int, delay: float = 0.0) -> void:
	var from: float = filled
	value = new_value
	_fill(from)
	_tween = create_tween()
	_tween.tween_method(_fill_step, from, float(value), maxf(fill_duration * absf(value - from) / max_value, 0.01)) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT).set_delay(delay)


func _fill(amount: float) -> void:
	if _tween != null:
		_tween.kill()
	_fill_step(amount)


func _fill_step(amount: float) -> void:
	filled = amount
	queue_redraw()


func _draw() -> void:
	var width: float = (size.x - slant - gap * (max_value - 1)) / max_value
	for i: int in max_value:
		var x: float = i * (width + gap)
		_draw_cell(x, width, unlit_color, unlit_color.darkened(0.3))
		var share: float = clampf(filled - i, 0.0, 1.0)
		if share > 0.0:
			_draw_cell(x, width * share, lit_color.lightened(0.22), lit_color.darkened(0.08))
		var outline: PackedVector2Array = _get_cell(x, width)
		outline.append(outline[0])
		draw_polyline(outline, ink_color, 2.5, true)


func _draw_cell(x: float, width: float, top: Color, bottom: Color) -> void:
	draw_polygon(_get_cell(x, width), PackedColorArray([top, top, bottom, bottom]))


func _get_cell(x: float, width: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(x + slant, 0.0), Vector2(x + slant + width, 0.0), Vector2(x + width, size.y), Vector2(x, size.y)])
