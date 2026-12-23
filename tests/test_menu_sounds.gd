extends SceneTree
## Headless check for the menu sounds: moving, accepting, opening and closing
## the pause menu each play theirs, and opening a menu doesn't count as moving.
## Run: godot --headless --path . --script res://tests/test_menu_sounds.gd

const Stages := preload("res://tests/stage_fixtures.gd")

var _failures: int = 0
var _sounds: MenuSounds
var _player: AudioStreamPlayer


func _initialize() -> void:
	await process_frame  # nothing is in the tree before the first frame
	_sounds = root.get_node("MenuAudio")
	_player = _sounds.get_node("Player")

	# 1. Title.
	change_scene_to_file(TitleScreen.SCENE_PATH)
	await _until(func() -> bool: return current_scene is TitleScreen)
	await _expect(null, "nothing as the title opens")
	await _press(KEY_DOWN)
	await _expect(_sounds.move_sound, "moving")
	await _press(KEY_DOWN)
	await _expect(_sounds.move_sound, "and on to the last")
	await _press(KEY_DOWN)
	await _expect(null, "nothing at the end of the list")
	await _press(KEY_UP)
	await _expect(_sounds.move_sound, "moving back")
	await _press(KEY_UP)
	await _press(KEY_ENTER)
	await _until(func() -> bool: return current_scene is Level)
	await _expect(_sounds.accept_sound, "Start, even though the scene changes")
	unload_current_scene()
	await process_frame

	# 2. Pause menu.
	var level: Level = Stages.basic()
	var menu: PauseMenu = load("res://scenes/ui/pause_menu.tscn").instantiate()
	menu.level = level
	level.add_child(menu)
	var box: DialogueBox = load("res://scenes/ui/dialogue_box.tscn").instantiate()
	box.pages = PackedStringArray(["Hi"])
	level.add_child(box)
	root.add_child(level)
	await _until(func() -> bool: return level.state == Level.State.PLAYING)
	await _press(KEY_ESCAPE)
	await _expect(_sounds.pause_open_sound, "opening the pause menu, while paused")
	await _press(KEY_ESCAPE)
	await _expect(_sounds.pause_close_sound, "closing it with Esc")
	await _press(KEY_ESCAPE)
	await _press(KEY_ENTER)
	await _expect(_sounds.pause_close_sound, "closing it with Resume")
	await _press(KEY_ESCAPE)
	await _press(KEY_DOWN)
	await _expect(_sounds.move_sound, "moving in it")
	await _press(KEY_ESCAPE)
	await _press(KEY_ESCAPE)
	await _expect(_sounds.pause_open_sound, "opening it again isn't moving")
	await _press(KEY_DOWN)
	await _press(KEY_DOWN)
	await _press(KEY_ENTER)
	await _expect(_sounds.accept_sound, "Restart stage")
	await _until(func() -> bool: return level.state == Level.State.PLAYING)

	# 3. Message boxes.
	box.open()
	await _until(func() -> bool: return root.gui_get_focus_owner() == box.get_node("%ContinueButton"))
	await _expect(null, "nothing as a message opens")
	await _press(KEY_ENTER)
	await _expect(_sounds.accept_sound, "closing a message")
	level.free()

	# 4. End menus: a press that is ignored while fading in stays silent.
	var game_over: GameOverMenu = load("res://scenes/ui/game_over_menu.tscn").instantiate()
	root.add_child(game_over)
	game_over.ask(3)
	(game_over.get_node("%RetryButton") as Button).pressed.emit()
	await _expect(null, "nothing for an ignored press")
	await _until(func() -> bool: return game_over._accepts_input)
	await _press(KEY_DOWN)
	await _expect(_sounds.move_sound, "moving in the game over menu")
	await _press(KEY_ENTER)
	await _expect(_sounds.accept_sound, "choosing in it")
	game_over.free()

	for _i in 10:
		await process_frame  # let sounds finish releasing before quitting
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


## Checks which sound was started last since the previous call (null = none).
## Not whether it is still playing: the move sound is over in a few frames.
func _expect(sound: AudioStream, label: String) -> void:
	await process_frame
	var played: String = _player.stream.resource_path.get_file() if _player.stream != null else "none"
	_check(_player.stream == sound and _player.can_process(), "%s (%s)" % [label, played])
	_player.stop()
	_player.stream = null


func _until(condition: Callable) -> void:
	# Real time, not frames: stages load in the background.
	var give_up_at: int = Time.get_ticks_msec() + 10000
	while Time.get_ticks_msec() < give_up_at:
		if condition.call() and not (root.get_node("Transition") as ScreenTransition).is_playing:
			return
		await physics_frame


func _press(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
