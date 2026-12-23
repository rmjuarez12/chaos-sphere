@tool
class_name HealthBar
extends Control
## Slanted health bar in the style of the menus. What was just lost stays
## visible for a moment before it drains away.

## Filled part of the bar, 0 to 1. Use change_to() to animate it.
@export_range(0.0, 1.0, 0.01) var fill: float = 1.0:
	set(value):
		fill = value
		queue_redraw()
## How far the top edge leans to the right.
@export_range(0.0, 60.0, 1.0, "suffix:px") var slant: float = 12.0:
	set(value):
		slant = value
		queue_redraw()

@export_group("Colours")
@export var full_color: Color = Color("2fc46a")
## Around half health.
@export var half_color: Color = Color("f2c230")
@export var low_color: Color = Color("e8352e")
## The part just lost.
@export var lost_color: Color = Color("ffffff")
@export var healed_flash_color: Color = Color("b8ffd0")
@export var border_color: Color = Color("f0f6fa")
@export var background_color: Color = Color(0.03, 0.03, 0.03, 0.85)

@export_group("Animation")
@export_range(0.0, 2.0, 0.05, "suffix:s") var fill_duration: float = 0.25
## How long the lost part stays before it drains.
@export_range(0.0, 2.0, 0.05, "suffix:s") var lost_delay: float = 0.4

const BORDER_WIDTH := 3.0
const OUTLINE_WIDTH := 2.0
const SCANLINE_STEP := 4.0

## End of the part just lost; the same as fill when nothing was.
var _lost_until: float = 1.0
var _flash: float = 0.0
var _tween: Tween


func _ready() -> void:
	resized.connect(queue_redraw)
	_lost_until = fill


## Shows the value at once, without effects.
func set_to(ratio: float) -> void:
	if _tween != null:
		_tween.kill()
	fill = ratio
	_lost_until = ratio
	_flash = 0.0


func change_to(ratio: float) -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	if ratio < fill:
		_lost_until = maxf(_lost_until, fill)
		_flash = 0.0
		fill = ratio
		_tween.tween_interval(lost_delay)
		_tween.tween_method(_set_lost_until, _lost_until, ratio, fill_duration)
	else:
		_lost_until = 0.0
		_tween.set_parallel()
		_tween.tween_property(self, ^"fill", ratio, fill_duration).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		_tween.tween_method(_set_flash, 1.0, 0.0, fill_duration * 2.0)


func get_fill_color() -> Color:
	if fill >= 0.5:
		return half_color.lerp(full_color, clampf((fill - 0.5) / 0.25, 0.0, 1.0))
	return low_color.lerp(half_color, clampf((fill - 0.25) / 0.25, 0.0, 1.0))


func _set_lost_until(value: float) -> void:
	_lost_until = value
	queue_redraw()


func _set_flash(value: float) -> void:
	_flash = value
	queue_redraw()


func _draw() -> void:
	_draw_part(0.0, 1.0, 0.0, Color("111111"), Color("111111"))
	_draw_part(0.0, 1.0, OUTLINE_WIDTH, border_color, border_color.darkened(0.2))
	var inset: float = OUTLINE_WIDTH + BORDER_WIDTH
	_draw_part(0.0, 1.0, inset, Color("111111"), Color("111111"))
	inset += 1.0
	_draw_part(0.0, 1.0, inset, background_color, background_color)
	if _lost_until > fill:
		_draw_part(fill, _lost_until, inset, lost_color, lost_color)
	if fill > 0.0:
		var color: Color = get_fill_color().lerp(healed_flash_color, _flash)
		_draw_part(0.0, fill, inset, color.lightened(0.15), color.darkened(0.3))
	var y: float = inset
	while y < size.y - inset:
		var left: float = _get_left(y, inset)
		draw_line(Vector2(left, y), Vector2(left + _get_length(inset), y), Color(0.0, 0.0, 0.0, 0.12), 1.0)
		y += SCANLINE_STEP


## Slice of the slanted shape from `from` to `to` (0 to 1), shrunk by `inset`.
func _draw_part(from: float, to: float, inset: float, top_color: Color, bottom_color: Color) -> void:
	var length: float = _get_length(inset)
	var top: float = _get_left(inset, inset)
	var bottom: float = _get_left(size.y - inset, inset)
	var points := PackedVector2Array([
		Vector2(top + length * from, inset), Vector2(top + length * to, inset),
		Vector2(bottom + length * to, size.y - inset), Vector2(bottom + length * from, size.y - inset),
	])
	if points[0].distance_to(points[1]) < 0.5:
		return
	draw_polygon(points, PackedColorArray([top_color, top_color, bottom_color, bottom_color]))
	draw_line(points[1], points[2], top_color.lerp(bottom_color, 0.5), 1.0, true)
	draw_line(points[3], points[0], top_color.lerp(bottom_color, 0.5), 1.0, true)


func _get_length(inset: float) -> float:
	return size.x - slant - inset * 2.0


func _get_left(y: float, inset: float) -> float:
	return inset + slant * (1.0 - y / size.y)
