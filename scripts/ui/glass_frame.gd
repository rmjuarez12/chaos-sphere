@tool
class_name GlassFrame
extends Control
## Menu background of teal glass: scanlines, a soft light across the middle, and
## a thin dark metal border with ornate corners. Drawn from shapes, so it stays
## sharp and fits any size. Only for the title screen; the other menus use MenuFrame.

@export var edge_color: Color = Color(0.01, 0.09, 0.13, 0.94):
	set(value):
		edge_color = value
		queue_redraw()
@export var middle_color: Color = Color(0.05, 0.4, 0.46, 0.9):
	set(value):
		middle_color = value
		queue_redraw()
@export var metal_color: Color = Color("c4d3da"):
	set(value):
		metal_color = value
		queue_redraw()
@export var border_color: Color = Color("06090d"):
	set(value):
		border_color = value
		queue_redraw()
@export_range(0.0, 0.5, 0.01) var scanline_strength: float = 0.16:
	set(value):
		scanline_strength = value
		queue_redraw()

const BORDER_WIDTH := 7.0
## Brightness down the glass: x = height (0 top, 1 bottom), y = share of middle_color.
const GLASS_STOPS: Array[Vector2] = [Vector2(0.0, 0.1), Vector2(0.3, 0.55), Vector2(0.62, 1.0), Vector2(1.0, 0.35)]


func _ready() -> void:
	resized.connect(queue_redraw)


func _draw() -> void:
	_draw_glass()
	_draw_border()
	for corner: Vector2 in [Vector2.ZERO, Vector2(1.0, 0.0), Vector2(0.0, 1.0), Vector2.ONE]:
		draw_set_transform(corner * size, 0.0, Vector2(1.0 - 2.0 * corner.x, 1.0 - 2.0 * corner.y))
		_draw_corner()
	draw_set_transform(Vector2.ZERO)


## Darker towards both ends.
func _draw_glass() -> void:
	var columns: Array[Vector2] = [Vector2(0.0, 0.25), Vector2(0.3, 1.0), Vector2(0.7, 1.0), Vector2(1.0, 0.25)]
	for row: int in GLASS_STOPS.size() - 1:
		for column: int in columns.size() - 1:
			var points := PackedVector2Array()
			var colors := PackedColorArray()
			for offset: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var across: Vector2 = columns[column + offset.x]
				var down: Vector2 = GLASS_STOPS[row + offset.y]
				points.append(Vector2(across.x, down.x) * size)
				colors.append(edge_color.lerp(middle_color, across.y * down.y))
			draw_polygon(points, colors)
	var y: float = 0.0
	while y < size.y:
		draw_rect(Rect2(0.0, y, size.x, 1.0), Color(0.0, 0.0, 0.0, scanline_strength))
		y += 3.0


func _draw_border() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	draw_rect(rect.grow(-BORDER_WIDTH * 0.5), border_color, false, BORDER_WIDTH)
	draw_rect(rect.grow(-1.0), metal_color.darkened(0.25), false, 1.5)
	draw_rect(rect.grow(-BORDER_WIDTH), metal_color.darkened(0.5), false, 1.0)


## For the top left corner; the others are mirrored.
func _draw_corner() -> void:
	# Dark plate with a stepped inner edge.
	var plate := PackedVector2Array([Vector2(-3, -3), Vector2(46, -3), Vector2(38, 7), Vector2(25, 9), Vector2(19, 19),
		Vector2(9, 25), Vector2(7, 38), Vector2(-3, 46)])
	draw_colored_polygon(plate, border_color)
	var edge: PackedVector2Array = plate.duplicate()
	edge.append(plate[0])
	draw_polyline(edge, metal_color, 1.5, true)
	# Curls along both sides, and a diamond in the corner.
	for flipped: bool in [false, true]:
		var curl := PackedVector2Array()
		for i: int in 15:
			var t: float = i / 14.0
			var point: Vector2 = Vector2(15, 3) + Vector2.from_angle(-PI * 0.5 + t * PI * 1.5) * lerpf(5.0, 1.5, t) + Vector2(4, 1)
			curl.append(Vector2(point.y, point.x) if flipped else point)
		draw_polyline(curl, metal_color, 1.2, true)
		var tip := PackedVector2Array([Vector2(25, 1), Vector2(40, -0.5), Vector2(27, 5)])
		if flipped:
			for i: int in tip.size():
				tip[i] = Vector2(tip[i].y, tip[i].x)
		draw_colored_polygon(tip, metal_color.darkened(0.15))
	var diamond := PackedVector2Array([Vector2(6, -1), Vector2(13, 6), Vector2(6, 13), Vector2(-1, 6)])
	draw_colored_polygon(diamond, metal_color)
	draw_colored_polygon(PackedVector2Array([Vector2(6, 2), Vector2(10, 6), Vector2(6, 10), Vector2(2, 6)]), Color("1d6fb8"))
