extends SceneTree
## Headless check for stage 1: the intro message holds the stage until it's
## closed, shows only once, and the stage can be cleared by playing it. A simple
## bot steers with the real tilt inputs through every coin and into the goal.
## Run: godot --headless --path . --script res://tests/test_stage_01.gd

const StageBot := preload("res://tests/stage_bot.gd")
const STAGE_PATH := "res://scenes/levels/stage_01.tscn"
const SIZES: Array[Vector2i] = [Vector2i(1152, 648), Vector2i(1536, 648), Vector2i(1152, 864)]

var _failures: int = 0
var _level: Level
var _ball: Ball
var _respawns: int = 0


func _initialize() -> void:
	await StageBot.choose_character(self)
	_level = load(STAGE_PATH).instantiate()
	_check(ResourceLoader.exists(_level.next_level_path), "leads on to the next stage")
	_level.next_level_path = ""  # restart instead, so the test stays here
	_level.fall_respawn_delay = 0.2
	_level.ball_respawned.connect(func() -> void: _respawns += 1)
	(_level.get_node("GoalSequence") as GoalSequence).orbit_duration = 0.3
	(_level.get_node("GoalSequence") as GoalSequence).float_duration = 0.2
	_level.start_sequence = null  # no opening shot (see test_start_sequence.gd)
	_level.results_screen = null  # carry on by itself after a clear
	root.add_child(_level)
	_ball = _level.get_node("Ball")
	var dialogue: DialogueBox = _level.intro_dialogue
	var button: Button = dialogue.get_node("%ContinueButton")
	var timer: LevelTimer = _level.level_timer
	await _wait_physics(60)

	# 1. The intro is up; the clock and the controls wait.
	_check(dialogue.visible and _level.state == Level.State.INTRO, "intro message shows at the start")
	_check(button.has_focus(), "its button has focus (keyboard / gamepad)")
	Input.action_press("tilt_forward")
	await _wait_physics(60)
	Input.action_release("tilt_forward")
	var drift: float = _ball.global_position.distance_to(_level.spawn_point.global_position)
	_check(drift < 0.05, "ball stays put meanwhile (%.3f m)" % drift)
	_check(is_equal_approx(timer.time_remaining, timer.time_limit), "countdown waits")

	# 2. The box fits the screen at the sizes the UI really gets.
	for size: Vector2i in SIZES:
		var viewport := SubViewport.new()
		viewport.size = size
		root.add_child(viewport)
		var copy: DialogueBox = (load("res://scenes/ui/dialogue_box.tscn") as PackedScene).instantiate()
		copy.title = dialogue.title
		copy.pages = dialogue.pages.slice(-1)  # the longest one, with the title
		viewport.add_child(copy)
		copy.open()
		await _wait_physics(40)
		var rect: Rect2 = (copy.get_node("%Panel") as Control).get_global_rect()
		_check(Rect2(Vector2.ZERO, Vector2(size)).encloses(rect), "fits at %s (%s)" % [size, rect])
		viewport.queue_free()
	await _wait_physics(3)
	button.grab_focus()

	# 3. Accept closes it and play starts.
	dialogue.finish_typing()
	for page in dialogue.pages.size() - 1:
		await _press_accept()
		_check(dialogue.visible and dialogue._page == page + 1 and dialogue.is_typing(), "accept turns the page")
		await _press_accept()
		_check(dialogue._page == page + 1 and not dialogue.is_typing(), "and shows the rest of it")
	await _press_accept()
	_check(not dialogue.visible and _level.state == Level.State.PLAYING, "accept closes it and starts play")
	await _wait_physics(10)
	_check(timer.time_remaining < timer.time_limit, "countdown runs")

	# 4. Falling out doesn't show it again.
	_ball.reset_to(Transform3D(Basis.IDENTITY, Vector3(0.0, -12.0, 12.0)))
	await _ball.teleported
	await _wait_until(func() -> bool: return _respawns >= 2, 200)
	_check(_level.state == Level.State.PLAYING and not dialogue.visible, "no intro on respawn")

	# 5. Stage content: coins, but no shard yet.
	_check(_level.get_coins_total() == 6 and not _level.has_shard(), "6 coins and no shard")

	# 6. Playable: the bot collects everything and clears it without falling.
	var bot := StageBot.new(_level, self)
	var coins: Array[Vector3] = []
	for coin: Node in _level.get_node("Coins").get_children():
		coins.append((coin as Node3D).global_position)
	var goal: Vector3 = (_level.get_node("Goal") as Node3D).global_position
	var route: Array[Vector3] = [coins[0], coins[1], coins[2], Vector3(0.0, 0.0, -22.0), coins[3],
		Vector3(3.0, 0.0, -26.0), Vector3(17.0, 0.0, -26.0), coins[4], Vector3(28.0, 0.0, -26.0),
		coins[5], Vector3(28.5, 0.0, -29.5), Vector3(28.0, 0.0, -26.0), goal + Vector3(1.0, 0.0, 0.0)]
	for point: Vector3 in route:
		await bot.go(point)
	bot.release()
	_check(bot.falls == 0, "bot never falls out")
	_check(_level.coins_collected == 6 and bot.completed == 1, "bot collects all coins and clears the stage (%d coins)"
		% _level.coins_collected)
	print("       cleared with %.1f s of %.0f s left" % [timer.time_remaining, timer.time_limit])

	# 7. The restart after clearing doesn't show the intro again.
	await _wait_until(func() -> bool: return _respawns >= 3, 300)
	_check(_level.state == Level.State.PLAYING and not dialogue.visible, "no intro on restart")

	# 8. The clock tower and its cogwheels are in the way of flying straight to the goal.
	await _test_flying()

	for _i in 10:
		await process_frame  # let sounds finish releasing before quitting
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


## Pip takes off at full speed from each side of the start and of the path after it.
func _test_flying() -> void:
	_level.free()
	var progress: PlayerProgress = root.get_node(^"GameProgress")
	var chosen: String = progress.selected_character
	progress.selected_character = "pip"
	_level = load(STAGE_PATH).instantiate()
	_level.start_sequence = null
	_level.intro_dialogue = null
	root.add_child(_level)
	_ball = _level.get_node("Ball")
	await _wait_physics(30)
	var goal: Vector3 = (_level.get_node("Goal") as Node3D).global_position
	var nearest: float = INF
	for from: Vector3 in [Vector3(-4.5, 0.0, 4.5), Vector3(4.5, 0.0, 4.5), Vector3(4.5, 0.0, -4.5), Vector3(0.0, 0.0, -12.0)] as Array[Vector3]:
		for aside: float in [-8.0, -4.0, 0.0, 4.0]:
			for delay: float in [0.0, 0.3]:
				var landed: Vector3 = await StageBot.new(_level, self).fly(from, goal + Vector3(aside, 0.0, -aside) * 0.5, delay)
				if landed != Vector3.INF:
					var distance: float = Vector2(landed.x - goal.x, landed.z - goal.z).length()
					if distance < 12.0:
						print("       from %s, %.0f aside, he lands %.0f m from the goal" % [from, aside, distance])
					nearest = minf(nearest, distance)
	_check(nearest > 12.0, "Pip can't fly from the first part to the goal (%.0f m from it at best)" % nearest)
	progress.selected_character = chosen


func _press_accept() -> void:
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = &"ui_accept"
		event.pressed = pressed
		Input.parse_input_event(event)
		await _wait_physics(3)


func _wait_until(condition: Callable, max_frames: int) -> void:
	for _i in max_frames:
		if condition.call():
			return
		await physics_frame


func _wait_physics(frames: int) -> void:
	for _i in frames:
		await physics_frame


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
