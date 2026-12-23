@tool
class_name MenuFrame
extends Control
## The box behind every menu and message: a rounded, flat-coloured panel with a
## thick trim and an ink outline, like the stages. Drawn from shapes, so it stays
## sharp and fits any size.

@export var panel_color: Color = Color("24427f"):
	set(value):
		panel_color = value
		queue_redraw()
@export var trim_color: Color = Color("ffd873"):
	set(value):
		trim_color = value
		queue_redraw()
@export var ink_color: Color = Color("0d1229"):
	set(value):
		ink_color = value
		queue_redraw()
@export_range(0.0, 20.0, 1.0, "suffix:px") var trim_width: float = 7.0:
	set(value):
		trim_width = value
		queue_redraw()
@export_range(0.0, 60.0, 1.0, "suffix:px") var corner_radius: float = 22.0:
	set(value):
		corner_radius = value
		queue_redraw()
## A line between two parts of the menu, from the top (0) to the bottom (1).
## 0 = none.
@export_range(0.0, 1.0, 0.01) var divider_position: float = 0.0:
	set(value):
		divider_position = value
		queue_redraw()

const INK_WIDTH := 3.0
const SHADOW_OFFSET := Vector2(0.0, 6.0)
## Height of the darker lower edge of the trim.
const TRIM_SHADE := 3.0


func _ready() -> void:
	resized.connect(queue_redraw)


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	draw_box(self, Rect2(rect.position + SHADOW_OFFSET, rect.size), Color(0.0, 0.0, 0.0, 0.3), corner_radius)
	draw_box(self, rect, ink_color, corner_radius)
	var trim: Rect2 = rect.grow(-INK_WIDTH)
	draw_box(self, trim, trim_color.darkened(0.25), corner_radius - INK_WIDTH)
	draw_box(self, trim.grow_individual(0.0, 0.0, 0.0, -TRIM_SHADE), trim_color, corner_radius - INK_WIDTH)
	var inner: Rect2 = trim.grow(-trim_width)
	var inner_radius: float = corner_radius - INK_WIDTH - trim_width
	draw_box(self, inner, ink_color, inner_radius)
	draw_box(self, inner.grow(-INK_WIDTH), panel_color, inner_radius - INK_WIDTH)
	if divider_position > 0.0:
		var y: float = roundf(size.y * divider_position)
		draw_box(self, Rect2(30.0, y - 1.5, size.x - 60.0, 3.0), panel_color.lightened(0.2), 1.5)


## A filled rounded rectangle; TitleSign and MenuCursor use it too.
static func draw_box(item: CanvasItem, rect: Rect2, color: Color, radius: float) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(maxi(0, roundi(radius)))
	box.corner_detail = 12
	item.draw_style_box(box, rect)
