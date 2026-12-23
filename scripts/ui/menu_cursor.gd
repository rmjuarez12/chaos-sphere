@tool
class_name MenuCursor
extends Control
## Highlight behind the selected menu row: a glowing bar across the panel and a
## round marker. The menu moves it to the selected button.

@export var bar_color: Color = Color("1f7a41"):
	set(value):
		bar_color = value
		queue_redraw()
## For options that can be selected but not used.
@export var disabled_bar_color: Color = Color("4a4f52"):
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
## How far the bar fades out at both ends.
@export_range(0.0, 100.0, 1.0) var end_fade: float = 16.0:
	set(value):
		end_fade = value
		queue_redraw()

@export var marker_color: Color = Color("2f86e0"):
	set(value):
		marker_color = value
		queue_redraw()
@export var marker_border_color: Color = Color.WHITE:
	set(value):
		marker_border_color = value
		queue_redraw()
@export_range(0.0, 10.0, 0.5) var marker_border_width: float = 2.5:
	set(value):
		marker_border_width = value
		queue_redraw()

## Strength of the bar down its height (0 top, 1 bottom): builds up, then cuts off.
const BAR_STOPS: Array[Vector2] = [
	Vector2(0.0, 0.0), Vector2(0.22, 0.2), Vector2(0.65, 0.82), Vector2(0.92, 1.0), Vector2(1.0, 0.0),
]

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
	var columns: Array[Vector2] = [
		Vector2(0.0, 0.0), Vector2(end_fade, 1.0), Vector2(size.x - end_fade, 1.0), Vector2(size.x, 0.0),
	]
	for row in BAR_STOPS.size() - 1:
		for column in columns.size() - 1:
			var points := PackedVector2Array()
			var colors := PackedColorArray()
			for offset: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var x: Vector2 = columns[column + offset.x]
				var y: Vector2 = BAR_STOPS[row + offset.y]
				points.append(Vector2(x.x, y.x * size.y))
				colors.append(Color(color, x.y * y.y))
			draw_polygon(points, colors)


func _draw_marker() -> void:
	draw_circle(marker_position + Vector2.ONE * 1.5, marker_radius, Color(0.0, 0.0, 0.0, 0.6), true, -1.0, true)
	draw_circle(marker_position, marker_radius, marker_border_color, true, -1.0, true)
	draw_circle(marker_position, maxf(marker_radius - marker_border_width, 0.0), marker_color, true, -1.0, true)
