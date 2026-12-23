extends SceneTree
## Headless check for the panels between screens: the scene changes only while
## the screen is covered, nothing runs or reacts meanwhile, and a second change
## can't start on top of the first.
## Run: godot --headless --path . --script res://tests/test_screen_transition.gd

var _failures: int = 0
var _transition: ScreenTransition


func _initialize() -> void:
	await process_frame  # nothing is in the tree before the first frame
	_transition = root.get_node("Transition")
	var panels: TransitionPanels = _transition.get_node("Panels")
	var circle: TransitionCircle = _transition.get_node("Circle")

	change_scene_to_file(TitleScreen.SCENE_PATH)
	await scene_changed
	var title := current_scene as TitleScreen
	_check(not _transition.visible and not paused, "hidden until it's needed")

	# 1. Title -> character select.
	title._start(false)
	_check(panels.visible and not circle.visible, "title to character select: panels")
	_check(_transition.visible and paused and _transition.is_playing, "starts at once and holds the game")
	ScreenTransition.go_to(title, "res://scenes/levels/stage_01.tscn")
	await _press(KEY_ENTER)
	var stayed_until_covered: bool = true
	var covered_at_change: bool = false
	var give_up_at: int = Time.get_ticks_msec() + 10000
	while Time.get_ticks_msec() < give_up_at:
		if not is_instance_valid(title) or current_scene != title:
			covered_at_change = not panels._is_uncovering and is_equal_approx(panels._progress, 1.0)
			break
		stayed_until_covered = stayed_until_covered and paused
		await process_frame
	_check(stayed_until_covered and covered_at_change, "changes only once fully covered")
	await _until(func() -> bool: return current_scene is CharacterSelect)
	_check(paused, "the new scene waits behind the panels")

	var music: GameMusic = root.get_node("MusicAudio")
	var player: AudioStreamPlayer = music.get_node("Player")
	await _until(func() -> bool: return player.stream == music.character_select_music and player.playing)
	_check(paused and not panels._is_uncovering, "its music starts while the screen is still covered")
	var music_started_at: float = Engine.get_process_frames()
	await _until(func() -> bool: return panels._is_uncovering)
	var delay: float = (Engine.get_process_frames() - music_started_at) / 60.0  # --fixed-fps 60
	_check(delay > _transition.reveal_delay - 0.1, "and the screen opens a moment later (%.2f s)" % delay)

	# 2. Input is ignored until the panels are gone.
	await _press(KEY_ENTER)
	await _press(KEY_ESCAPE)
	await _until(func() -> bool: return not _transition.is_playing)
	var select := current_scene as CharacterSelect
	_check(select != null and not select._is_leaving, "early presses do nothing, and the second change was ignored")
	_check(not paused and not _transition.visible, "gone and running again")
	await _press(KEY_ESCAPE)
	_check(_transition.is_playing, "input works again")
	_check(panels.visible and not circle.visible, "back to the title: panels")
	await _until(func() -> bool: return current_scene is TitleScreen and not _transition.is_playing)

	# 3. A stage starts its opening shot as the panels leave.
	ScreenTransition.go_to(current_scene, "res://scenes/levels/stage_01.tscn")
	_check(circle.visible and not panels.visible, "a circle everywhere else")
	await _until(func() -> bool: return current_scene is Level)
	var level := current_scene as Level
	_check(level != null and paused and not level.start_sequence.is_playing, "the opening shot waits")
	await _until(func() -> bool: return not _transition.is_playing)
	_check(level.start_sequence.is_playing and level.state == Level.State.STARTING, "and plays from there")

	# 4. A missing scene leaves the game usable.
	print("  (an error about missing.tscn is expected here)")
	ScreenTransition.go_to(level, "res://missing.tscn")
	await _until(func() -> bool: return not _transition.is_playing)
	_check(current_scene == level and not paused, "a missing scene changes nothing")

	unload_current_scene()
	for _i in 10:
		await process_frame  # let sounds finish releasing before quitting
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _until(condition: Callable) -> void:
	# Real time, not frames: stages load in the background.
	var give_up_at: int = Time.get_ticks_msec() + 10000
	while Time.get_ticks_msec() < give_up_at:
		if condition.call():
			return
		await process_frame


func _press(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
		await process_frame


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
