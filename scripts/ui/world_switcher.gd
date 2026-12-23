class_name WorldSwitcher
extends Control
## Name of the world a menu shows, between arrows to the worlds before and after.
## Left and right are up to the menu; this only takes clicks on the arrows.

signal switched(step: int)

@export var arrow_size: Vector2 = Vector2(14.0, 22.0)
## From the sides to the arrows.
@export var arrow_margin: float = 18.0
@export var arrow_color: Color = Color(1.0, 0.85, 0.3)
## With no more worlds that way.
@export var idle_arrow_color: Color = Color(0.31, 0.42, 0.66)
@export var ink_color: Color = Color("0d1229")

var _has_previous: bool = false
var _has_next: bool = false

@onready var _label: Label = $Label


func show_world(world: WorldData, has_previous: bool, has_next: bool) -> void:
	_label.text = world.get_title()
	_has_previous = has_previous
	_has_next = has_next
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	var reach: float = arrow_margin * 2.0 + arrow_size.x
	if click.position.x < reach:
		switched.emit(-1)
	elif click.position.x > size.x - reach:
		switched.emit(1)


func _draw() -> void:
	_draw_arrow(arrow_margin + arrow_size.x, -1.0, _has_previous)
	_draw_arrow(size.x - arrow_margin - arrow_size.x, 1.0, _has_next)


func _draw_arrow(x: float, direction: float, is_usable: bool) -> void:
	var y: float = size.y * 0.5
	var points := PackedVector2Array([Vector2(x, y - arrow_size.y * 0.5), Vector2(x + arrow_size.x * direction, y),
		Vector2(x, y + arrow_size.y * 0.5)])
	draw_colored_polygon(points, arrow_color if is_usable else idle_arrow_color)
	points.append(points[0])
	draw_polyline(points, ink_color, 2.0, true)
