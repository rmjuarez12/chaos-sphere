@tool
class_name MenuFrame
extends Control
## Arcade-style frame drawn over a dark panel: white border with thick, cut
## corners and silver stars, a soft inner glow, scanlines and a grey sheen.
## Drawn from shapes, so it stays sharp and fits any size.

## Size of one "pixel" of the design; borders, scanlines and stars scale with it.
@export_range(1.0, 4.0, 0.25) var unit: float = 2.0:
	set(value):
		unit = value
		queue_redraw()

@export_group("Border")
@export var border_color: Color = Color("f0f6fa"):
	set(value):
		border_color = value
		queue_redraw()
@export var border_edge_color: Color = Color("bfc3c6"):
	set(value):
		border_edge_color = value
		queue_redraw()
@export var glow_color: Color = Color("34393a"):
	set(value):
		glow_color = value
		queue_redraw()
@export var star_color: Color = Color("a9b8c2"):
	set(value):
		star_color = value
		queue_redraw()

@export_group("Surface")
@export_range(0.0, 0.2, 0.005) var scanline_strength: float = 0.025:
	set(value):
		scanline_strength = value
		queue_redraw()
@export_range(0.0, 0.5, 0.01) var sheen_strength: float = 0.14:
	set(value):
		sheen_strength = value
		queue_redraw()
## Where the sheen ends in its bright line, from the top (0) to the bottom (1).
@export_range(0.0, 1.0, 0.01) var sheen_position: float = 0.66:
	set(value):
		sheen_position = value
		queue_redraw()

const OUTLINE_WIDTH := 1.0
const GAP_WIDTH := 1.0
const BORDER_WIDTH := 3.0
const GLOW_WIDTH := 6.0
const CORNER_LENGTH := 32.0
const CORNER_WIDTH := 3.0
const SHEEN_HEIGHT := 36.0
const STAR_RADIUS := 8.0


func _ready() -> void:
	resized.connect(queue_redraw)


func _draw() -> void:
	_draw_scanlines()
	_draw_sheen()
	_draw_glow()
	_draw_border()
	for corner: Vector2 in [Vector2.ZERO, Vector2(size.x, 0.0), Vector2(0.0, size.y), size]:
		_draw_corner(corner)


func _draw_scanlines() -> void:
	var color := Color(1.0, 1.0, 1.0, scanline_strength)
	var y: float = 0.0
	while y < size.y:
		draw_rect(Rect2(0.0, y, size.x, unit), color)
		y += unit * 2.0


func _draw_sheen() -> void:
	var bottom: float = roundf(size.y * sheen_position)
	var top: float = bottom - SHEEN_HEIGHT * unit
	var clear := Color(1.0, 1.0, 1.0, 0.0)
	var bright := Color(1.0, 1.0, 1.0, sheen_strength)
	_draw_gradient(Rect2(0.0, top, size.x, bottom - top), clear, clear, bright, bright)
	draw_rect(Rect2(0.0, bottom - unit * 2.0, size.x, unit * 2.0), bright)


func _draw_glow() -> void:
	var edge: float = (OUTLINE_WIDTH + GAP_WIDTH + BORDER_WIDTH) * unit
	var inner: Rect2 = Rect2(Vector2.ZERO, size).grow(-edge)
	var width: float = GLOW_WIDTH * unit
	var clear := Color(glow_color, 0.0)
	_draw_gradient(Rect2(inner.position, Vector2(inner.size.x, width)), glow_color, glow_color, clear, clear)
	_draw_gradient(Rect2(inner.position.x, inner.end.y - width, inner.size.x, width), clear, clear, glow_color, glow_color)
	_draw_gradient(Rect2(inner.position, Vector2(width, inner.size.y)), glow_color, clear, clear, glow_color)
	_draw_gradient(Rect2(inner.end.x - width, inner.position.y, width, inner.size.y), clear, glow_color, glow_color, clear)


## From the outside in: grey line, black gap, white band with greyer edges.
func _draw_border() -> void:
	_draw_ring(0.0, OUTLINE_WIDTH, Color("6b7476"))
	_draw_ring(OUTLINE_WIDTH, GAP_WIDTH, Color("111111"))
	_draw_ring(OUTLINE_WIDTH + GAP_WIDTH, BORDER_WIDTH, border_edge_color)
	_draw_ring(OUTLINE_WIDTH + GAP_WIDTH + 0.75, BORDER_WIDTH - 1.5, border_color)


func _draw_ring(inset: float, width: float, color: Color) -> void:
	draw_rect(Rect2(Vector2.ZERO, size).grow(-(inset + width * 0.5) * unit), color, false, width * unit)


## The border gets thicker towards the corner, ending in a slanted cut.
func _draw_corner(corner: Vector2) -> void:
	var inward := Vector2(1.0 if corner.x == 0.0 else -1.0, 1.0 if corner.y == 0.0 else -1.0) * unit
	var near: float = OUTLINE_WIDTH + GAP_WIDTH + 0.75
	var far: float = OUTLINE_WIDTH + GAP_WIDTH + BORDER_WIDTH + CORNER_WIDTH
	var arm := PackedVector2Array([
		Vector2(near, near), Vector2(CORNER_LENGTH, near),
		Vector2(CORNER_LENGTH - far + near, far), Vector2(near, far),
	])
	var other_arm := PackedVector2Array()
	for i in arm.size():
		arm[i] *= inward
		other_arm.append(corner + Vector2(arm[i].y * inward.x / inward.y, arm[i].x * inward.y / inward.x))
		arm[i] += corner
	_draw_shape(arm, border_color)
	_draw_shape(other_arm, border_color)

	var center: Vector2 = corner + inward * 4.0
	_draw_star(center, STAR_RADIUS + 1.0, Color("20262a"), Color("20262a"))
	_draw_star(center, STAR_RADIUS, star_color.lightened(0.35), star_color.darkened(0.45))


## Eight points, each with a light and a dark half, like cut metal.
func _draw_star(center: Vector2, radius: float, light: Color, dark: Color) -> void:
	for i in 8:
		var angle: float = i * TAU / 8.0
		var length: float = radius if i % 2 == 0 else radius * 0.8
		var tip: Vector2 = center + Vector2.from_angle(angle) * length * unit
		for side: float in [-1.0, 1.0]:
			var notch: Vector2 = center + Vector2.from_angle(angle + side * TAU / 16.0) * radius * 0.55 * unit
			draw_colored_polygon(PackedVector2Array([center, tip, notch]), light if side < 0.0 else dark)


func _draw_shape(points: PackedVector2Array, color: Color) -> void:
	draw_colored_polygon(points, color)
	var outline: PackedVector2Array = points.duplicate()
	outline.append(points[0])
	draw_polyline(outline, color, 1.0, true)


## Colors clockwise from the top left corner.
func _draw_gradient(rect: Rect2, a: Color, b: Color, c: Color, d: Color) -> void:
	draw_polygon(
		PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]),
		PackedColorArray([a, b, c, d]))
