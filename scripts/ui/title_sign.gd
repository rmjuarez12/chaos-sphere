@tool
class_name TitleSign
extends Control
## The coloured tag behind a menu's title. Child of the Label, shown behind it,
## and as wide as its text. See scenes/ui/title_sign.tscn.

@export var tag_color: Color = Color("3b7de0"):
	set(value):
		tag_color = value
		queue_redraw()
@export var ink_color: Color = Color("0d1229"):
	set(value):
		ink_color = value
		queue_redraw()
## Space around the text.
@export var margin: Vector2 = Vector2(22.0, 6.0):
	set(value):
		margin = value
		queue_redraw()
@export_range(0.0, 40.0, 1.0, "suffix:px") var corner_radius: float = 16.0:
	set(value):
		corner_radius = value
		queue_redraw()

const INK_WIDTH := 3.0
const SHADOW_OFFSET := Vector2(0.0, 5.0)
## Height of the darker lower edge.
const SHADE_HEIGHT := 5.0

@onready var _label: Label = get_parent() as Label


func _ready() -> void:
	if _label != null:
		_label.minimum_size_changed.connect(queue_redraw)
		_label.resized.connect(queue_redraw)


func _draw() -> void:
	if _label == null or _label.text.is_empty():
		return
	var tag: Rect2 = Rect2(Vector2.ZERO, _label.get_minimum_size()).grow_individual(margin.x, margin.y, margin.x, margin.y)
	var inner: Rect2 = tag.grow(-INK_WIDTH)
	MenuFrame.draw_box(self, Rect2(tag.position + SHADOW_OFFSET, tag.size), Color(0.0, 0.0, 0.0, 0.3), corner_radius)
	MenuFrame.draw_box(self, tag, ink_color, corner_radius)
	MenuFrame.draw_box(self, inner, tag_color.darkened(0.3), corner_radius - INK_WIDTH)
	MenuFrame.draw_box(self, inner.grow_individual(0.0, 0.0, 0.0, -SHADE_HEIGHT), tag_color, corner_radius - INK_WIDTH)
