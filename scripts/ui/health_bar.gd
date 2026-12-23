@tool
class_name HealthBar
extends Control
## Rounded health bar in the style of the menus (see MenuFrame). What was just lost stays
## visible for a moment before it drains away.

## Filled part of the bar, 0 to 1. Use change_to() to animate it.
@export_range(0.0, 1.0, 0.01) var fill: float = 1.0:
	set(value):
		fill = value
		queue_redraw()

@export_group("Colours")
@export var full_color: Color = Color("2fc46a")
## Around half health.
@export var half_color: Color = Color("f2c230")
@export var low_color: Color = Color("e8352e")
## The part just lost.
@export var lost_color: Color = Color("ffffff")
@export var healed_flash_color: Color = Color("b8ffd0")
@export var trim_color: Color = Color("ffd873")
@export var ink_color: Color = Color("0d1229")
@export var background_color: Color = Color("24427f")

@export_group("Size")
@export_range(0.0, 10.0, 0.5, "suffix:px") var trim_width: float = 4.0
@export_range(0.0, 30.0, 0.5, "suffix:px") var corner_radius: float = 11.0

@export_group("Animation")
@export_range(0.0, 2.0, 0.05, "suffix:s") var fill_duration: float = 0.25
## How long the lost part stays before it drains.
@export_range(0.0, 2.0, 0.05, "suffix:s") var lost_delay: float = 0.4

const INK_WIDTH := 2.0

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
	var rect := Rect2(Vector2.ZERO, size)
	MenuFrame.draw_box(self, rect, ink_color, corner_radius)
	var trim: Rect2 = rect.grow(-INK_WIDTH)
	MenuFrame.draw_box(self, trim, trim_color, corner_radius - INK_WIDTH)
	var inner: Rect2 = trim.grow(-trim_width)
	var radius: float = corner_radius - INK_WIDTH - trim_width
	MenuFrame.draw_box(self, inner, ink_color, radius)
	inner = inner.grow(-INK_WIDTH)
	radius = maxf(radius - INK_WIDTH, 2.0)
	MenuFrame.draw_box(self, inner, background_color, radius)
	if _lost_until > fill:
		_draw_part(inner, _lost_until, lost_color, radius)
	if fill > 0.0:
		_draw_part(inner, fill, get_fill_color().lerp(healed_flash_color, _flash), radius)


## Fills the inside up to `ratio` (0 to 1): darker below, with a shine on top.
func _draw_part(inner: Rect2, ratio: float, color: Color, radius: float) -> void:
	var part := Rect2(inner.position, Vector2(inner.size.x * ratio, inner.size.y))
	MenuFrame.draw_box(self, part, color.darkened(0.25), radius)
	part.size.y *= 0.75
	MenuFrame.draw_box(self, part, color, radius)
	if part.size.x > radius * 3.0:
		var shine := Rect2(part.position + Vector2(radius, 1.5), Vector2(part.size.x - radius * 2.0, inner.size.y * 0.18))
		MenuFrame.draw_box(self, shine, color.lightened(0.45), shine.size.y * 0.5)
