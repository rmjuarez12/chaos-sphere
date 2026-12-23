extends SceneTree
## Headless check for the options menu: every sound is on the right audio bus;
## keys, gamepad and mouse change the values, which apply right away; they are
## saved apart from the progress; and it opens from the title and pause menus
## and gives the selection back.
## Run: godot --headless --path . --script res://tests/test_options_menu.gd

const Stages := preload("res://tests/stage_fixtures.gd")
const OPTIONS_MENU := preload("res://scenes/ui/options_menu.tscn")
const TEST_FILE := "user://test_settings.json"
const SIZES: Array[Vector2i] = [Vector2i(1152, 648), Vector2i(1536, 648), Vector2i(1152, 864)]

var _failures: int = 0
var _settings: GameSettings


func _initialize() -> void:
	await process_frame  # nothing is in the tree before the first frame
	_settings = root.get_node("Settings")
	_check(_settings._save_path.is_empty(), "tests stay away from the player's settings")
	_test_buses()
	await _test_title()
	await _test_pause()
	await _test_saving()
	await _test_layout()
	_settings._save_path = ""
	_settings.reset()
	_remove_files()
	for _i in 10:
		await process_frame  # let sounds finish releasing before quitting
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


## Anything left on Master would ignore the sliders.
func _test_buses() -> void:
	var counts: Dictionary[StringName, int] = {}
	for path: String in _find_scenes("res://scenes"):
		var state: SceneState = (load(path) as PackedScene).get_state()
		for node in state.get_node_count():
			if not String(state.get_node_type(node)).begins_with("AudioStreamPlayer"):
				continue
			var bus: StringName = &"Master"
			for property in state.get_node_property_count(node):
				if state.get_node_property_name(node, property) == &"bus":
					bus = state.get_node_property_value(node, property)
			counts[bus] = counts.get(bus, 0) + 1
			_check(bus in GameSettings.BUSES and AudioServer.get_bus_index(bus) > 0,
				"%s %s plays on %s" % [path.get_file(), state.get_node_name(node), bus])
	_check(counts.size() == 3, "all three are used (%s)" % counts)


func _test_title() -> void:
	change_scene_to_file(TitleScreen.SCENE_PATH)
	await _until(func() -> bool: return current_scene is TitleScreen)
	var menu: OptionsMenu = current_scene.get_node("%OptionsMenu")
	var music: OptionRow = menu.get_node("%MusicRow")
	var sounds: OptionRow = menu.get_node("%SoundsRow")
	var voices: OptionRow = menu.get_node("%VoicesRow")
	var fullscreen: OptionRow = menu.get_node("%FullscreenRow")
	var options_button: Button = current_scene.get_node("%OptionsButton")
	_check(not menu.visible, "closed at first")
	await _press(KEY_DOWN)
	await _press(KEY_ENTER)
	_check(menu.visible and music.has_focus() and music.value == 10, "opens from the title, on Music at full")
	_check(not (current_scene.get_node("%Panel") as Control).visible, "in place of the title's menu")

	# Keys.
	await _press(KEY_RIGHT)
	_check(music.value == 10 and music.has_focus(), "no louder than full")
	await _press(KEY_LEFT)
	_check(_settings.get_volume(&"Music") == 9 and _get_volume(&"Music") < 1.0, "left turns the music down")
	_check(is_equal_approx(_get_volume(&"Sounds"), 1.0) and is_equal_approx(_get_volume(&"Voices"), 1.0), "and only the music")
	for _i in 12:
		await _press(KEY_LEFT)
	_check(music.value == 0 and _is_muted(&"Music"), "down to silence")
	await _press(KEY_RIGHT)
	_check(music.value == 1 and not _is_muted(&"Music") and _get_volume(&"Music") > 0.0, "and back")
	await _press(KEY_ENTER)
	_check(music.value == 1 and menu.visible, "Enter does nothing on a bar")

	# Gamepad.
	await _press_button(JOY_BUTTON_DPAD_DOWN)
	await _press_button(JOY_BUTTON_DPAD_LEFT)
	_check(sounds.has_focus() and _settings.get_volume(&"Sounds") == 9, "the D-pad works too")
	for strength: float in [-0.6, -0.8, -1.0, 0.0]:
		var stick := InputEventJoypadMotion.new()
		stick.axis = JOY_AXIS_LEFT_X
		stick.axis_value = strength
		await _send(stick)
	_check(sounds.value == 8, "pushing the stick is one step (%d)" % sounds.value)

	# Mouse.
	await _click(voices, voices._get_bar().position.x + voices._get_bar().size.x * 0.45)
	_check(voices.value == 5 and _settings.get_volume(&"Voices") == 5, "clicking the bar sets it (%d)" % voices.value)
	var player: AudioStreamPlayer = menu.get_node("VoicePlayer")
	_check(player.stream != null and player.bus == &"Voices", "and a voice line plays")
	await _click(voices, voices._get_bar().end.x + voices.arrow_gap + 4.0)
	_check(voices.value == 6, "clicking an arrow is one step")
	await _click(voices, 60.0)
	_check(voices.value == 6, "clicking the name changes nothing")

	# Fullscreen.
	await _press(KEY_DOWN)
	await _press(KEY_ENTER)
	_check(fullscreen.has_focus() and _settings.is_fullscreen and fullscreen._word.text == "On", "Enter switches to fullscreen")
	await _press(KEY_LEFT)
	_check(not _settings.is_fullscreen, "left switches back")
	await _click(fullscreen, fullscreen._get_bar().get_center().x)
	_check(_settings.is_fullscreen, "clicking the word switches once")
	await _press(KEY_LEFT)

	# Closing.
	await _press(KEY_DOWN)
	await _press(KEY_ENTER)
	_check(not menu.visible and options_button.has_focus(), "Back returns to Options on the title")
	await _press(KEY_ENTER)
	_check(menu.visible and music.value == 1 and voices.value == 6, "opening again shows the current values")
	await _press(KEY_ESCAPE)
	_check(not menu.visible and options_button.is_visible_in_tree(), "Esc closes it")
	unload_current_scene()
	await process_frame


func _test_pause() -> void:
	var level: Level = Stages.basic()
	var pause: PauseMenu = load("res://scenes/ui/pause_menu.tscn").instantiate()
	pause.level = level
	level.add_child(pause)
	root.add_child(level)
	await _until(func() -> bool: return level.state == Level.State.PLAYING)
	var menu: OptionsMenu = pause.get_node("%OptionsMenu")
	var options_button: Button = pause.get_node("%OptionsButton")
	var panel: Control = pause.get_node("%Panel")
	await _press(KEY_ESCAPE)
	for _i in 3:
		await _press(KEY_DOWN)
	await _press(KEY_ENTER)
	_check(menu.visible and not panel.visible and paused, "opens from the pause menu, still paused")
	var before: int = _settings.get_volume(&"Music")
	await _press(KEY_RIGHT)
	_check(_settings.get_volume(&"Music") == before + 1, "and works while paused")
	for close: Callable in [_press.bind(KEY_ESCAPE), _press.bind(KEY_P), _press_button.bind(JOY_BUTTON_B), _press_button.bind(JOY_BUTTON_START)]:
		await close.call()
		_check(not menu.visible and panel.visible and paused and options_button.has_focus(), "closing it leads back to the pause menu")
		await _press(KEY_ENTER)
	await _press(KEY_ESCAPE)
	await _press(KEY_ESCAPE)
	_check(not paused and not pause.visible, "then Esc resumes")
	level.free()


func _test_saving() -> void:
	_remove_files()
	_settings.use_save_file(TEST_FILE)
	_check(_settings.get_volume(&"Music") == 10, "no file: everything at full")
	_settings.set_volume(&"Music", 3)
	_settings.set_volume(&"Voices", 0)
	_settings.is_fullscreen = true
	await process_frame
	_settings._save_path = ""
	_settings.reset()
	_settings.use_save_file(TEST_FILE)
	_check(_settings.get_volume(&"Music") == 3 and _settings.get_volume(&"Voices") == 0 and _settings.get_volume(&"Sounds") == 10, "volumes are remembered")
	_check(_settings.is_fullscreen and _is_muted(&"Voices") and _get_volume(&"Music") < 0.2, "and applied, with fullscreen")
	_settings._save_path = ""
	SaveFile.write(TEST_FILE, {"version": 1, "volumes": {"Music": 99, "Sounds": "loud"}, "fullscreen": 3})
	_settings.use_save_file(TEST_FILE)
	_check(_settings.get_volume(&"Music") == 10 and _settings.get_volume(&"Sounds") == 10 and not _settings.is_fullscreen, "nonsense in the file is ignored")


func _test_layout() -> void:
	for size: Vector2i in SIZES:
		var viewport := SubViewport.new()
		viewport.size = size
		root.add_child(viewport)
		var menu: OptionsMenu = OPTIONS_MENU.instantiate()
		viewport.add_child(menu)
		menu.show()
		await process_frame
		await process_frame
		var panel: Rect2 = (menu.get_node("%Panel") as Control).get_global_rect()
		_check(Rect2(Vector2.ZERO, Vector2(size)).encloses(panel), "fits at %s" % size)
		_check(panel.encloses((menu.get_node("%Rows") as Control).get_global_rect()), "rows inside the panel")
		viewport.free()


func _find_scenes(folder: String) -> PackedStringArray:
	var found := PackedStringArray()
	for file: String in DirAccess.get_files_at(folder):
		if file.get_extension() == "tscn":
			found.append(folder.path_join(file))
	for sub: String in DirAccess.get_directories_at(folder):
		found.append_array(_find_scenes(folder.path_join(sub)))
	return found


func _get_volume(bus: StringName) -> float:
	return AudioServer.get_bus_volume_linear(AudioServer.get_bus_index(bus))


func _is_muted(bus: StringName) -> bool:
	return AudioServer.is_bus_mute(AudioServer.get_bus_index(bus))


func _remove_files() -> void:
	for ending: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(TEST_FILE + ending):
			DirAccess.remove_absolute(TEST_FILE + ending)


func _until(condition: Callable) -> void:
	# Real time, not frames: stages load in the background.
	var give_up_at: int = Time.get_ticks_msec() + 10000
	while Time.get_ticks_msec() < give_up_at:
		if condition.call() and not (root.get_node("Transition") as ScreenTransition).is_playing:
			return
		await physics_frame


func _click(row: OptionRow, x: float) -> void:
	var at: Vector2 = root.get_final_transform() * (row.get_global_transform_with_canvas() * Vector2(x, row.size.y * 0.5))
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = at
		event.global_position = at
		event.pressed = pressed
		await _send(event)


func _press(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		await _send(event)


func _press_button(button: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		await _send(event)


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	await process_frame
	await process_frame


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
