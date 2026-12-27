class_name InputGlyph
extends Control
## Picture of the keys or the controller button an action is on, for the device
## in use. Takes them from the input map, so it stays right if they change there.
## Everything is drawn here: no image files.

## One action: its key or button, which can be a pressed stick. Four (up, left, down, right): the key cluster
## or the stick. Two (left, right): their keys or shoulder buttons side by side.
@export var actions: Array[StringName] = []

@export_group("Size")
@export_range(10.0, 100.0, 1.0, "suffix:px") var key_size: float = 32.0
@export_range(0.0, 20.0, 1.0, "suffix:px") var key_gap: float = 4.0
@export_range(10.0, 100.0, 1.0, "suffix:px") var button_radius: float = 24.0

@export_group("Colours")
@export var key_color: Color = Color("f4f7fa")
@export var key_side_color: Color = Color("9fb0c4")
@export var key_text_color: Color = Color("1a2130")
@export var outline_color: Color = Color("0b0e14")
@export var button_color: Color = Color("262c38")
@export var button_border_color: Color = Color("f4f7fa")

const OUTLINE := 3.0
## Height of the key's front edge.
const KEY_SIDE := 4.0
const FONT_SIZE := 26
const SHOULDER_SIZE := Vector2(46.0, 30.0)
const SHOULDER_GAP := 10.0

const FACE_BUTTONS: Array[JoyButton] = [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y]
## By position, in the order of FACE_BUTTONS: bottom, right, left, top.
const XBOX_LETTERS := "ABXY"
const NINTENDO_LETTERS := "BAYX"
const XBOX_COLORS: Array[Color] = [Color("7ddc4a"), Color("ff5a50"), Color("4fa8ff"), Color("ffd23c")]
const PLAYSTATION_COLORS: Array[Color] = [Color("8db8ff"), Color("ff7b7b"), Color("f39ad6"), Color("5fe0b8")]

var _device: ActiveInput.Device = ActiveInput.Device.KEYBOARD


func _ready() -> void:
	var input := get_node_or_null(^"/root/InputDevice") as ActiveInput
	if input != null:
		input.changed.connect(show_device)
		_device = input.device
	show_device(_device)


func show_device(device: ActiveInput.Device) -> void:
	_device = device
	update_minimum_size()
	queue_redraw()


func _get_minimum_size() -> Vector2:
	if _device != ActiveInput.Device.KEYBOARD:
		if actions.size() == 2:
			return Vector2(SHOULDER_SIZE.x * 2.0 + SHOULDER_GAP, SHOULDER_SIZE.y) + Vector2(OUTLINE, OUTLINE) * 2.0
		return Vector2.ONE * (button_radius + OUTLINE) * 2.0
	var area := Rect2()
	for key: Rect2 in _get_key_rects():
		area = area.merge(key)
	return area.size + Vector2(OUTLINE, OUTLINE) * 2.0


func _draw() -> void:
	if _device == ActiveInput.Device.KEYBOARD:
		var origin: Vector2 = (size - _get_minimum_size()) * 0.5 + Vector2(OUTLINE, OUTLINE)
		var keys: Array[Rect2] = _get_key_rects()
		for i in keys.size():
			_draw_key(Rect2(keys[i].position + origin, keys[i].size), get_key_name(actions[i]))
	elif actions.size() == 4:
		_draw_stick(size * 0.5)
	elif actions.size() == 2:
		_draw_shoulders(size * 0.5)
	elif _get_button(actions[0]) in [JOY_BUTTON_LEFT_STICK, JOY_BUTTON_RIGHT_STICK]:
		_draw_stick_press(size * 0.5, "L" if _get_button(actions[0]) == JOY_BUTTON_LEFT_STICK else "R")
	else:
		_draw_button(size * 0.5, FACE_BUTTONS.find(_get_button(actions[0])))


## What's printed on the action's first key, in the player's own keyboard layout
## (ZQSD instead of WASD on a French one).
static func get_key_name(action: StringName) -> String:
	for event: InputEvent in InputMap.action_get_events(action):
		var key := event as InputEventKey
		if key == null:
			continue
		if key.physical_keycode == KEY_NONE:
			return OS.get_keycode_string(key.keycode)
		# Without a window (tests) there's no layout to ask for.
		if DisplayServer.get_name() == "headless":
			return OS.get_keycode_string(key.physical_keycode)
		return OS.get_keycode_string(DisplayServer.keyboard_get_label_from_physical(key.physical_keycode))
	return ""


static func _get_button(action: StringName) -> JoyButton:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventJoypadButton:
			return (event as InputEventJoypadButton).button_index
	return JOY_BUTTON_INVALID


func _get_key_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	if actions.size() != 4:
		for action: StringName in actions:
			var text_width: float = _get_font().get_string_size(get_key_name(action), HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
			# A long name is a wide key: the space bar.
			var left: float = rects[-1].end.x + key_gap if not rects.is_empty() else 0.0
			rects.append(Rect2(left, 0.0, key_size if text_width < key_size - 8.0 else text_width + 60.0, key_size))
		return rects
	var step: float = key_size + key_gap
	for cell: Vector2 in [Vector2(1, 0), Vector2(0, 1), Vector2(1, 1), Vector2(2, 1)]:
		rects.append(Rect2(cell * step, Vector2.ONE * key_size))
	return rects


func _draw_key(rect: Rect2, text: String) -> void:
	_draw_box(rect.grow(OUTLINE), outline_color, 8)
	_draw_box(rect, key_side_color, 6)
	var top := Rect2(rect.position, rect.size - Vector2(0.0, KEY_SIDE))
	_draw_box(top, key_color, 6)
	_draw_text(top.get_center(), text, FONT_SIZE, key_text_color)


func _draw_box(rect: Rect2, color: Color, corner: int) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(corner)
	draw_style_box(box, rect)


func _draw_disc(center: Vector2, radius: float, color: Color) -> void:
	draw_circle(center, radius, color, true, -1.0, true)


## A stick seen from above, with an arrow for each way it goes.
func _draw_stick(center: Vector2) -> void:
	_draw_disc(center, button_radius + OUTLINE, outline_color)
	_draw_disc(center, button_radius, button_border_color)
	_draw_disc(center, button_radius - 2.5, button_color)
	for i in 4:
		var out: Vector2 = Vector2.UP.rotated(i * PI * 0.5)
		var side: Vector2 = out.orthogonal() * 4.0
		var base: Vector2 = center + out * (button_radius - 8.5)
		draw_colored_polygon(PackedVector2Array([base + side, base + out * 4.5, base - side]), button_border_color)
	_draw_disc(center, button_radius * 0.56, button_border_color)
	_draw_disc(center, button_radius * 0.56 - 2.5, button_color.lightened(0.2))
	_draw_text(center, "L", 22, button_border_color)


## A stick with an arrow that pushes it in, and the name it has on that controller.
func _draw_stick_press(center: Vector2, side: String) -> void:
	_draw_disc(center, button_radius + OUTLINE, outline_color)
	_draw_disc(center, button_radius, button_border_color)
	_draw_disc(center, button_radius - 2.5, button_color)
	var tip: Vector2 = center + Vector2.UP * (button_radius - 14.0)
	draw_colored_polygon(PackedVector2Array([tip + Vector2(-6.0, -7.0), tip + Vector2(6.0, -7.0), tip]), button_border_color)
	var text: String = side
	match _device:
		ActiveInput.Device.XBOX:
			text += "S"
		ActiveInput.Device.PLAYSTATION:
			text += "3"
	_draw_text(center + Vector2.DOWN * 5.0, text, 22, button_border_color)


func _draw_shoulders(center: Vector2) -> void:
	for side: int in [-1, 1]:
		var at: Vector2 = center + Vector2(side * (SHOULDER_SIZE.x + SHOULDER_GAP) * 0.5, 0.0)
		var rect := Rect2(at - SHOULDER_SIZE * 0.5, SHOULDER_SIZE)
		_draw_box(rect.grow(OUTLINE), outline_color, 13)
		_draw_box(rect, button_border_color, 10)
		_draw_box(rect.grow(-2.5), button_color, 8)
		var text: String = "L" if side < 0 else "R"
		match _device:
			ActiveInput.Device.XBOX:
				text += "B"
			ActiveInput.Device.PLAYSTATION:
				text += "1"
		_draw_text(at, text, 22, button_border_color)


## `face` = place in FACE_BUTTONS.
func _draw_button(center: Vector2, face: int) -> void:
	_draw_disc(center, button_radius + OUTLINE, outline_color)
	_draw_disc(center, button_radius, button_border_color)
	_draw_disc(center, button_radius - 2.5, button_color)
	if face < 0:
		return
	match _device:
		ActiveInput.Device.PLAYSTATION:
			_draw_playstation_symbol(center, face)
		ActiveInput.Device.NINTENDO:
			_draw_text(center, NINTENDO_LETTERS[face], 36, button_border_color)
		_:
			_draw_text(center, XBOX_LETTERS[face], 36, XBOX_COLORS[face])


func _draw_playstation_symbol(center: Vector2, face: int) -> void:
	var color: Color = PLAYSTATION_COLORS[face]
	var r: float = button_radius * 0.42
	match FACE_BUTTONS[face]:
		JOY_BUTTON_A:
			draw_line(center + Vector2(-r, -r), center + Vector2(r, r), color, 4.0, true)
			draw_line(center + Vector2(-r, r), center + Vector2(r, -r), color, 4.0, true)
		JOY_BUTTON_B:
			draw_arc(center, r * 1.15, 0.0, TAU, 32, color, 4.0, true)
		JOY_BUTTON_X:
			draw_rect(Rect2(center - Vector2(r, r), Vector2(r, r) * 2.0), color, false, 4.0)
		JOY_BUTTON_Y:
			var points := PackedVector2Array()
			for i in 5:  # past the start, so the last corner is closed too
				points.append(center + Vector2(0.0, 2.0) + Vector2.UP.rotated(i * TAU / 3.0) * r * 1.35)
			draw_polyline(points, color, 4.0, true)


func _draw_text(center: Vector2, text: String, font_size: int, color: Color) -> void:
	var font: Font = _get_font()
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	# Capitals are about 0.6 of the font size tall.
	draw_string(font, center + Vector2(-width * 0.5, font_size * 0.3), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _get_font() -> Font:
	return get_theme_font(&"font", &"Label")
