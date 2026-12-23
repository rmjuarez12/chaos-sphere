class_name OptionRow
extends Button
## Menu row with a value that left and right change: a bar of blocks, or a word
## if `names` has one for each value. Pressing a row with words goes on to the
## next one. With the mouse, click the arrows or straight on the bar.

signal value_changed(value: int)

@export var names: PackedStringArray = []
@export_range(1, 10, 1) var max_value: int = 10

@export_group("Look")
## From the row's right edge.
@export var right_margin: float = 40.0
## Moves the bar and arrows down, level with the font's letters.
@export var bar_drop: float = 3.0
## The same for the word.
@export var word_drop: float = 5.0
@export var bar_size: Vector2 = Vector2(220.0, 16.0)
@export var arrow_size: Vector2 = Vector2(11.0, 16.0)
@export var arrow_gap: float = 14.0
@export var arrow_color: Color = Color(1.0, 0.85, 0.3)
## At either end of the range.
@export var idle_arrow_color: Color = Color(0.31, 0.42, 0.66)
@export var ink_color: Color = Color("0d1229")

var value: int = 0:
	set(new_value):
		value = clampi(new_value, 0, _get_last())
		_show_value()

var _pips: StatPips
var _word: Label


func _ready() -> void:
	if names.is_empty():
		_pips = StatPips.new()
		_pips.max_value = max_value
		_add(_pips)
	else:
		_word = Label.new()
		_word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_word.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_word.add_theme_font_override("font", get_theme_font("font"))
		_word.add_theme_font_size_override("font_size", get_theme_font_size("font_size"))
		_add(_word)
	pressed.connect(_on_pressed)
	resized.connect(_place)
	_place()
	_show_value()


func _gui_input(event: InputEvent) -> void:
	for step: int in [-1, 1]:
		var action: StringName = &"ui_left" if step < 0 else &"ui_right"
		if event.is_action_pressed(action, true):
			accept_event()
			# A stick keeps sending events while it's held.
			if not event is InputEventJoypadMotion or Input.is_action_just_pressed_by_event(action, event):
				_change_to(value + step)
			return
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT and _click(click.position.x):
		accept_event()


func _draw() -> void:
	var bar: Rect2 = _get_bar()
	_draw_arrow(bar.position.x - arrow_gap, -1.0, value > 0)
	_draw_arrow(bar.end.x + arrow_gap, 1.0, value < _get_last())


func _draw_arrow(x: float, direction: float, is_usable: bool) -> void:
	var y: float = size.y * 0.5 + bar_drop
	var color: Color = arrow_color if is_usable else idle_arrow_color
	var points := PackedVector2Array([Vector2(x, y - arrow_size.y * 0.5), Vector2(x + arrow_size.x * direction, y),
		Vector2(x, y + arrow_size.y * 0.5)])
	draw_colored_polygon(points, color)
	points.append(points[0])
	draw_polyline(points, ink_color, 2.0, true)


## Returns whether the click hit an arrow or the bar.
func _click(x: float) -> bool:
	var bar: Rect2 = _get_bar()
	if x < bar.position.x - arrow_gap * 0.5 - arrow_size.x * 3.0 or x > bar.end.x + arrow_gap * 0.5 + arrow_size.x * 3.0:
		return false
	if x < bar.position.x:
		_change_to(value - 1)
	elif x > bar.end.x:
		_change_to(value + 1)
	elif _pips != null:
		_change_to(ceili((x - bar.position.x) / bar.size.x * max_value))
	else:
		return false  # a word: the button's own press goes on to the next one
	return true


func _on_pressed() -> void:
	if not names.is_empty():
		_change_to(posmod(value + 1, names.size()))


func _change_to(new_value: int) -> void:
	var before: int = value
	value = new_value
	if value != before:
		value_changed.emit(value)


func _show_value() -> void:
	if _pips != null:
		_pips.value = value
	if _word != null:
		_word.text = names[value]
	queue_redraw()


func _get_last() -> int:
	return max_value if names.is_empty() else names.size() - 1


func _get_bar() -> Rect2:
	var right: float = size.x - right_margin - arrow_size.x - arrow_gap
	return Rect2(Vector2(right - bar_size.x, (size.y - bar_size.y) * 0.5 + bar_drop), bar_size)


func _add(control: Control) -> void:
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(control)


func _place() -> void:
	var bar: Rect2 = _get_bar()
	if _pips != null:
		_pips.position = bar.position
		_pips.size = bar.size
	if _word != null:
		_word.position = Vector2(bar.position.x, word_drop)
		_word.size = Vector2(bar.size.x, size.y)
	queue_redraw()
