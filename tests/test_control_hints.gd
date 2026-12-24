extends SceneTree
## Headless check for the control hints: only on stage 1 of the normal game and
## while playing, and their pictures follow the device in use.
## Run: godot --headless --path . --script res://tests/test_control_hints.gd

const Device := ActiveInput.Device

var _failures: int = 0
var _progress: PlayerProgress
var _input: ActiveInput


func _initialize() -> void:
	await process_frame  # nothing is in the tree before the first frame
	_progress = root.get_node("GameProgress")
	_input = root.get_node("InputDevice")
	_progress.clear()
	_test_identify()
	await _test_switching()
	await _test_stage()
	await _test_elsewhere()
	_progress.clear()
	for _i in 10:
		await process_frame
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _test_identify() -> void:
	print("  -- telling controllers apart")
	for pad: Array in [
		["DualSense Wireless Controller", {"vendor_id": "1356"}, Device.PLAYSTATION],
		["Wireless Controller", {"vendor_id": "1356"}, Device.PLAYSTATION],
		["PS4 Controller", {}, Device.PLAYSTATION],
		["Nintendo Switch Pro Controller", {"vendor_id": "1406"}, Device.NINTENDO],
		["Joy-Con (L/R)", {}, Device.NINTENDO],
		["Xbox Series X Controller", {"vendor_id": "1118"}, Device.XBOX],
		["Some USB Gamepad", {"vendor_id": "4660"}, Device.XBOX],
		["", {}, Device.XBOX],
	]:
		_check(ActiveInput.identify(pad[0], pad[1]) == pad[2], "%s is %s" % [pad[0], Device.keys()[pad[2]]])


## Id 7: no real controller has it, so it counts as an unknown one (Xbox).
func _test_switching() -> void:
	print("  -- switching devices")
	await _send_key()
	_check(_input.device == Device.KEYBOARD, "a key: keyboard")
	await _send_stick(0.2)
	_check(_input.device == Device.KEYBOARD, "a drifting stick doesn't count")
	await _send_stick(0.9)
	_check(_input.device == Device.XBOX, "the stick: controller")
	await _send_key()
	_check(_input.device == Device.KEYBOARD, "a key: back to keyboard")
	await _send_button()
	_check(_input.device == Device.XBOX, "a button: controller")
	Input.joy_connection_changed.emit(7, false)
	_check(_input.device == Device.KEYBOARD, "unplugged: keyboard")
	paused = true
	await _send_button()
	_check(_input.device == Device.XBOX, "also while paused")
	paused = false
	await _send_key()


func _test_stage() -> void:
	print("  -- stage 1")
	_progress.selected_character = "bolt"
	var level: Level = await _open("res://scenes/levels/stage_01.tscn")
	var hints: ControlHints = level.get_node("Hud/ControlHints")
	_check(not hints.visible, "not during the opening shot")
	level.start_sequence.skip()
	await _until(func() -> bool: return level.state == Level.State.INTRO)
	_check(not hints.visible, "nor behind the welcome box")
	await _until(func() -> bool: return not (level.intro_dialogue.get_node("%ContinueButton") as Button).disabled)
	level.intro_dialogue.close()
	await _until(func() -> bool: return level.state == Level.State.PLAYING)
	_check(hints.is_visible_in_tree() and (hints.get_node("%Ability") as Control).visible, "there once the ball can roll")

	var move: InputGlyph = hints.get_node("%MoveGlyph")
	var ability: InputGlyph = hints.get_node("%AbilityGlyph")
	var camera: InputGlyph = hints.get_node("%CameraGlyph")
	_check(camera.actions.map(InputGlyph.get_key_name) == ["Q", "E"] and not camera._get_key_rects()[0].intersects(camera._get_key_rects()[1]), "Q and E side by side")
	_check(camera.actions.map(InputGlyph._get_button) == [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER], "L and R on a controller")
	_check(move.actions.map(InputGlyph.get_key_name) == ["W", "A", "S", "D"] and InputGlyph.get_key_name(ability.actions[0]) == "Space", "WASD and Space")
	var space_width: float = ability.size.x
	await _send_stick(0.9)
	await process_frame
	_check(ability.size.x < space_width and is_equal_approx(ability.size.x, ability.get_minimum_size().x), "a button takes the place of the space bar")
	_check(InputGlyph.FACE_BUTTONS.find(InputGlyph._get_button(&"power")) == 0, "the bottom one")
	await _send_key()
	await _send_stick(0.0)
	await process_frame
	_check(ability.size.x == space_width, "and back")

	for device: Device in Device.values():
		move.show_device(device)
		ability.show_device(device)
		camera.show_device(device)
		await process_frame
		await process_frame
		var screen: Rect2 = hints.get_viewport_rect()
		_check(screen.encloses(move.get_global_rect()) and screen.encloses(ability.get_global_rect()) and screen.encloses(camera.get_global_rect()), "%s fits" % Device.keys()[device])

	level._on_ball_fell(level.ball)
	_check(hints.visible, "stays through a fall")
	await _until(func() -> bool: return level.state == Level.State.PLAYING)
	level.level_completed.emit()
	_check(not hints.visible, "gone at the goal")
	level.ball_respawned.emit()
	_check(hints.visible, "back with a restart")
	level.game_over.emit()
	_check(not hints.visible, "gone at game over")

	_progress.selected_character = ""
	level = await _open("res://scenes/levels/stage_01.tscn")
	_check(not (level.get_node("Hud/ControlHints/%Ability") as Control).visible, "no ability without a character")


func _test_elsewhere() -> void:
	print("  -- not anywhere else")
	for i in range(2, 6):
		var level: Level = await _open("res://scenes/levels/stage_0%d.tscn" % i)
		_check(level.find_children("*", "ControlHints", true, false).is_empty(), "stage %d has none" % i)
	_progress.is_time_attack = true
	var run: Level = await _open("res://scenes/levels/stage_01.tscn")
	run.time_attack_dialogue = null
	run.intro_dialogue = null
	run.start_sequence.skip()
	await _until(func() -> bool: return run.state == Level.State.PLAYING)
	_check(run.state == Level.State.PLAYING and not (run.get_node("Hud/ControlHints") as Control).visible, "nor in Time Attack")
	unload_current_scene()


func _open(path: String) -> Level:
	unload_current_scene()
	var level: Level = load(path).instantiate()
	root.add_child(level)
	current_scene = level
	await process_frame
	await process_frame
	return level


func _send_key() -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_F9
	event.pressed = true
	await _send(event)


func _send_button() -> void:
	var event := InputEventJoypadButton.new()
	event.device = 7
	event.button_index = JOY_BUTTON_Y
	event.pressed = true
	await _send(event)


func _send_stick(value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = 7
	event.axis = JOY_AXIS_RIGHT_X
	event.axis_value = value
	await _send(event)


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	await process_frame
	await process_frame


func _until(condition: Callable) -> bool:
	for _i in 900:
		if condition.call():
			return true
		await physics_frame
	return false


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
