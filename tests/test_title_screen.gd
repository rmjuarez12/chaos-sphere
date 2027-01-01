extends SceneTree
## Headless check for the title screen and game over menu: the game opens on
## the title, Start leads through the character select to a fresh run, every "Back to title" gets there, a
## game over can be retried, and the menus fit the screen.
## Run: godot --headless --path . --script res://tests/test_title_screen.gd

const Stages := preload("res://tests/stage_fixtures.gd")
const GAME_OVER_MENU := preload("res://scenes/ui/game_over_menu.tscn")
const RESULTS_SCREEN := preload("res://scenes/ui/results_screen.tscn")
const PAUSE_MENU := preload("res://scenes/ui/pause_menu.tscn")
const SIZES: Array[Vector2i] = [Vector2i(1152, 648), Vector2i(1536, 648), Vector2i(1152, 864)]

var _failures: int = 0
var _level: Level


func _initialize() -> void:
	await process_frame  # nothing is in the tree before the first frame
	var progress: PlayerProgress = root.get_node("GameProgress")
	progress.clear()
	_check(ProjectSettings.get_setting("application/run/main_scene") == TitleScreen.SCENE_PATH, "the game opens on the title")

	# 1. The title.
	change_scene_to_file(TitleScreen.SCENE_PATH)
	_check(await _until_title(), "title loads")
	var title := current_scene as TitleScreen
	var from: float = (title.get_node("%Name") as Control).position.y
	await _wait_physics(10)
	_check((title.get_node("%Name") as Control).position.y != from, "the name sways")
	var start_button: Button = title.get_node("%StartButton")
	var quit_button: Button = title.get_node("%QuitButton")
	_check(start_button.has_focus() and _is_highlighted(start_button) and not _is_highlighted(quit_button), "Start is selected and highlighted")
	await _press(KEY_DOWN)
	_check((title.get_node("%OptionsButton") as Button).has_focus(), "down skips the locked Time Attack")
	await _press(KEY_DOWN)
	_check(quit_button.has_focus() and _is_highlighted(quit_button) and not _is_highlighted(start_button), "then Quit")
	for _i in 2:
		await _press(KEY_UP)
	_check(start_button.has_focus(), "up goes back to Start")
	await _move_mouse(quit_button, Vector2.ZERO)
	_check(not quit_button.has_focus(), "a resting mouse doesn't change the selection")
	await _move_mouse(quit_button, Vector2(2.0, 0.0))
	_check(quit_button.has_focus(), "a moving one does")
	for _i in 2:
		await _press(KEY_UP)

	# 2. Start: stage 1 with full health; achievements stay.
	progress.carried_health = 9
	progress.mark_shard_obtained("stage_03")
	progress.record_time("stage_01", 12.5)
	await _press(KEY_ENTER)
	_check(await _until(func() -> bool: return current_scene is CharacterSelect), "Start leads to the character select")
	await _press(KEY_ENTER)
	_check(await _until(func() -> bool: return current_scene is StageSelect), "then to the stage select, with stage 1 cleared")
	await _press(KEY_UP)
	await _press(KEY_ENTER)
	_check(await _until(func() -> bool: return current_scene is CaptureStory), "stage 1 starts with the story")
	await _press(KEY_ESCAPE)
	_check(await _until_level(), "which leads to it")
	_check((root.get_node("Transition/Circle") as Control).visible, "with the circle")
	_level = current_scene as Level
	_check(_level.get_stage_id() == "stage_01" and _level.health == 100, "stage 1, full health (%d)" % _level.health)
	_check(progress.has_shard("stage_03") and progress.get_best_time("stage_01") == 12.5, "shards and best times stay")

	# 3. Pause menu -> title.
	_level.intro_dialogue = null
	_level.start_sequence.skip()
	await _until_playing()
	await _press(KEY_ESCAPE)
	_check(paused, "paused")
	for _i in 4:
		await _press(KEY_DOWN)
	await _press(KEY_ENTER)
	_check(await _until_title() and not paused, "Back to title in the pause menu")

	# 4. Game over: the menu waits; retry starts over with full health.
	_use_fixture()
	await _wait_physics(10)
	await _until_playing()
	await _lose_last_hp()
	var menu: GameOverMenu = _level.game_over_menu
	_check(menu.visible and not (_level.get_node("Hud") as Hud).visible, "game over menu comes up, HUD hidden")
	await _wait_physics(60)
	_check(_level.state == Level.State.GAME_OVER, "and waits")
	_check((menu.get_node("%RetryButton") as Button).has_focus() and "100 HP" in (menu.get_node("%HintLabel") as Label).text, "Retry is selected and tells the HP")
	var cursor: MenuCursor = menu.get_node("%Cursor")
	_check(cursor.visible and is_equal_approx(cursor.global_position.y, (menu.get_node("%RetryButton") as Button).global_position.y), "and highlighted")
	await _press(KEY_ENTER)
	await _until_playing()
	_check(not menu.visible and _level.health == 100 and (_level.get_node("Hud") as Hud).visible, "Retry starts over with full health")

	# 5. A second game over -> title.
	await _lose_last_hp()
	await _press(KEY_DOWN)
	await _press(KEY_ENTER)
	_check(await _until_title(), "Back to title after a game over")

	# 6. Results -> title.
	_use_fixture()
	await _wait_physics(10)
	await _until_playing()
	_level._on_goal_reached(_level.ball)
	await _until_open(_level.results_screen)
	await _press(KEY_DOWN)
	await _press(KEY_ENTER)
	_check(await _until_title(), "Back to title in the results")
	_check(progress.has_shard("stage_03"), "shards still there")
	unload_current_scene()

	await _test_layout()
	for number in range(1, 6):
		var level: Level = load("res://scenes/levels/stage_%02d.tscn" % number).instantiate()
		_check(level.game_over_menu != null, "stage %d has the game over menu" % number)
		level.free()
	for _i in 10:
		await process_frame  # let sounds finish releasing before quitting
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _test_layout() -> void:
	for size: Vector2i in SIZES:
		for scene: PackedScene in [load(TitleScreen.SCENE_PATH), GAME_OVER_MENU, RESULTS_SCREEN, PAUSE_MENU]:
			var viewport := SubViewport.new()
			viewport.size = size
			root.add_child(viewport)
			var menu: Node = scene.instantiate()
			viewport.add_child(menu)
			if menu is CanvasLayer:
				(menu as CanvasLayer).show()
				(menu.get_node("%HintLabel") as Label).text = "Ends this run. Shards and best times are saved."
			for _i in 3:
				await process_frame
			var screen := Rect2(Vector2.ZERO, Vector2(size))
			var outside: Array[Node] = menu.find_children("*", "Control", true, false).filter(func(n: Node) -> bool:
				return (n as Control).is_visible_in_tree() and not screen.encloses((n as Control).get_global_rect()))
			_check(outside.is_empty(), "%s fits at %s %s" % [menu.name, size, outside])
			viewport.free()


## A small stage with the menus, as the current scene.
func _use_fixture() -> void:
	unload_current_scene()
	_level = Stages.basic()
	_level.fall_respawn_delay = 0.1
	_level.game_over_menu_delay = 0.1
	_level.goal_sequence.orbit_duration = 0.1
	_level.goal_sequence.float_duration = 0.1
	_level.game_over_menu = GAME_OVER_MENU.instantiate()
	_level.add_child(_level.game_over_menu)
	_level.results_screen = RESULTS_SCREEN.instantiate()
	_level.add_child(_level.results_screen)
	root.add_child(_level)
	current_scene = _level


func _is_highlighted(button: Button) -> bool:
	return (button.get_node("Highlight") as MenuCursor).visible


func _lose_last_hp() -> void:
	_level.health = 1
	_level._on_ball_fell(_level.ball)
	await _until_open(_level.game_over_menu)


func _until_open(menu: ChoiceMenu) -> void:
	await _until(func() -> bool: return menu._accepts_input)
	await process_frame


func _until_playing() -> void:
	await _until(func() -> bool: return _level.state == Level.State.PLAYING)


func _until_title() -> bool:
	return await _until(func() -> bool: return current_scene is TitleScreen)


func _until_level() -> bool:
	return await _until(func() -> bool: return current_scene is Level)


func _until(condition: Callable) -> bool:
	# Real time, not frames: stages load in the background.
	var give_up_at: int = Time.get_ticks_msec() + 10000
	while Time.get_ticks_msec() < give_up_at:
		if condition.call() and not (root.get_node("Transition") as ScreenTransition).is_playing:
			return true
		await physics_frame
	return false


func _move_mouse(over: Control, by: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = over.get_global_rect().get_center()
	event.global_position = event.position
	event.relative = by
	root.push_input(event, true)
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


func _wait_physics(frames: int) -> void:
	for _i in frames:
		await physics_frame


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
