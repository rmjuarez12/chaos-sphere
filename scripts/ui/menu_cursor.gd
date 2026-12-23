@tool
class_name MenuCursor
extends Control
## Highlight behind the selected menu row: a bright bar across the panel and a
## gold coin. The menu moves it to the selected button.

@export var bar_color: Color = Color("f08a24"):
	set(value):
		bar_color = value
		queue_redraw()
## For options that can be selected but not used.
@export var disabled_bar_color: Color = Color("4a5f92"):
	set(value):
		disabled_bar_color = value
		queue_redraw()
## Center of the marker, from the top left of the row.
@export var marker_position: Vector2 = Vector2(33.0, 24.0):
	set(value):
		marker_position = value
		queue_redraw()
@export_range(4.0, 40.0, 0.5) var marker_radius: float = 10.0:
	set(value):
		marker_radius = value
		queue_redraw()
## Space left free at both ends of the bar.
@export_range(0.0, 100.0, 1.0) var end_margin: float = 8.0:
	set(value):
		end_margin = value
		queue_redraw()

@export var marker_color: Color = Color("ffe05a"):
	set(value):
		marker_color = value
		queue_redraw()
@export var marker_border_color: Color = Color("0d1229"):
	set(value):
		marker_border_color = value
		queue_redraw()
@export_range(0.0, 10.0, 0.5) var marker_border_width: float = 2.5:
	set(value):
		marker_border_width = value
		queue_redraw()

var is_disabled: bool = false


func _ready() -> void:
	resized.connect(queue_redraw)


func move_to(button: Button) -> void:
	global_position.y = button.global_position.y
	is_disabled = button.disabled
	queue_redraw()


func _draw() -> void:
	_draw_bar(disabled_bar_color if is_disabled else bar_color)
	_draw_marker()


func _draw_bar(color: Color) -> void:
	var bar: Rect2 = Rect2(Vector2.ZERO, size).grow_individual(-end_margin, -1.0, -end_margin, -1.0)
	MenuFrame.draw_box(self, bar, color.darkened(0.25), 10.0)
	MenuFrame.draw_box(self, bar.grow_individual(0.0, 0.0, 0.0, -3.0), color, 10.0)


func _draw_marker() -> void:
	draw_circle(marker_position + Vector2.ONE * 1.5, marker_radius, Color(0.0, 0.0, 0.0, 0.6), true, -1.0, true)
	draw_circle(marker_position, marker_radius, marker_border_color, true, -1.0, true)
	draw_circle(marker_position, maxf(marker_radius - marker_border_width, 0.0), marker_color, true, -1.0, true)
