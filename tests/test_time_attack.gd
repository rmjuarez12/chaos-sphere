extends SceneTree
## Headless check for Time Attack: chosen on the title, every stage comes without
## collectibles, gates, checkpoints or messages (but one as the run begins) and can be cleared right away; the
## clock counts up through falls and from stage to stage; 0 HP ends the run; the
## ending ranks the total; and none of it touches the normal game's progress.
## Run: godot --headless --path . --script res://tests/test_time_attack.gd

var _failures: int = 0
var _progress: PlayerProgress


func _initialize() -> void:
	await process_frame  # nothing is in the tree before the first frame
	_progress = root.get_node("GameProgress")
	WorldCatalog.folder = "res://tests/one_world"  # however many the game has
	_progress.clear()
	_progress.record_time("stage_01", 50.0)

	print("  -- locked until every shard is found")
	_progress.mark_shard_obtained("stage_06")  # from a stage that's gone
	for stage: StageData in WorldCatalog.get_stages():
		await _check_lock(true)
		if stage.has_shard:
			_progress.mark_shard_obtained(stage.id)
	await _check_lock(false)
	var shards: int = _progress.get_shard_count()

	print("  -- from the title")
	await _choose_on_title("%TimeAttackButton")
	_check(_progress.is_time_attack, "Time Attack is on")
	await _press(KEY_ENTER)
	_check(await _until(func() -> bool: return current_scene is Level), "the character select leads straight to a stage")
	_check((current_scene as Level).get_stage_id() == "stage_01", "stage 1, even with more unlocked")

	print("  -- every stage in a row")
	for stage: StageData in WorldCatalog.get_stages():
		await _clear_stage(current_scene as Level, stage)
	_check_ending(1000.0, "C", "Run Complete!")
	_check(_progress.get_best_run_time(_progress.selected_character) > 1000.0, "the run is remembered")
	_check(_progress.get_best_time("stage_01") == 50.0 and not _progress.is_cleared("stage_02") and not _progress.is_cleared("stage_05"), "best times and unlocked stages as before")
	_check(WorldCatalog.get_stages().all(func(stage: StageData) -> bool: return _progress.get_best_rank(stage.id) == StageRank.Grade.NONE), "no ranks")
	_check(_progress.get_shard_count() == shards, "no more shards")

	await _test_unlock_message()
	await _test_clock()
	await _test_game_over()
	await _test_ending()

	print("  -- the normal game again")
	await _choose_on_title("%StartButton")
	_check(not _progress.is_time_attack, "Start turns it off")
	unload_current_scene()
	var level: Level = load("res://scenes/levels/stage_03.tscn").instantiate()
	root.add_child(level)
	await process_frame
	_check(level.get_coins_total() == 7 and level.has_shard() and level.checkpoint_dialogue != null
		and _leftovers(level).any(func(n: Node) -> bool: return n is SectionGate), "everything is back")
	level.free()

	_progress.clear()
	for _i in 10:
		await process_frame  # let sounds finish releasing before quitting
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


## Drops the ball into the goal at once, then goes on to the next scene.
func _clear_stage(level: Level, stage: StageData) -> void:
	_check(level != null and level.get_stage_id() == stage.id, stage.display_name)
	var boxes: Array[Node] = level.find_children("*", "DialogueBox", true, false)
	level.goal_sequence.orbit_duration = 0.1
	level.goal_sequence.float_duration = 0.1
	level.start_sequence.skip()
	if _stage_number(stage) == 0:
		await _close_opening_message(level)
	_check(await _until(func() -> bool: return level.state == Level.State.PLAYING), "starts%s" % (" after it" if _stage_number(stage) == 0 else " without a message"))
	_check(_leftovers(level).is_empty(), "no collectibles or gates %s" % [_leftovers(level)])
	var hud: Node = level.get_node("Hud")
	_check(not (hud.get_node("%CoinLabel") as Label).visible and not (hud.get_node("%ShardLabel") as Label).visible, "nor in the HUD")

	var timer: LevelTimer = level.level_timer
	_check(absf(timer.get_shown_time() - _progress.get_run_time()) < 0.5 and absf(_progress.get_run_time() - 200.0 * _stage_number(stage)) < 2.0,
		"the clock goes on from the stages before (%.1f s)" % timer.get_shown_time())
	timer.elapsed_time = 200.0  # past every normal limit
	for _i in 5:
		await physics_frame
	_check(level.state == Level.State.PLAYING and timer.get_shown_time() > 200.0 and timer.state == LevelTimer.State.NORMAL, "and has no limit")
	_check((hud.get_node("%TimerLabel") as Label).text == Hud.format_time(timer.get_shown_time()), "shown in the HUD")

	var goal: Goal = level.find_children("*", "Goal", true, false)[0]
	await _put_ball(level, goal.global_position + Vector3.UP * level.ball.ball_radius)
	_check(level.state == Level.State.GOAL_REACHED, "the goal is open")
	_check(boxes.all(func(box: Node) -> bool: return not (box as DialogueBox).visible), "no message came up")
	await _until(func() -> bool: return level.results_screen._accepts_input)
	var results: ResultsScreen = level.results_screen
	_check((results.get_node("%TimeValue") as Label).text.begins_with("200.") and not (results.get_node("%BestValue") as Label).visible
		and not (results.get_node("%RankBox") as Control).visible, "results: the time, without best or rank")
	_check((results.get_node("%TotalValue") as Label).text == Hud.format_time(_progress.get_run_time()), "the total so far")
	_check(not (results.get_node("%ReplayButton") as Button).visible, "and no Replay")
	await _press(KEY_ENTER)
	await _until(func() -> bool: return current_scene != null and current_scene != level)


## The run's only message; the clock waits for it.
func _close_opening_message(level: Level) -> void:
	var box: DialogueBox = level.get_node("TimeAttackDialogue")
	_check(await _until(func() -> bool: return box.is_open and not (box.get_node("%ContinueButton") as Button).disabled), "the run opens with a message")
	_check(not (level.get_node("IntroDialogue") as DialogueBox).is_open and box.pages.size() == 1, "its own, on one page")
	for _i in 30:
		await physics_frame
	_check(level.state == Level.State.INTRO and level.level_timer.get_shown_time() == 0.0, "the clock waits for it")
	box.finish_typing()
	await _press(KEY_ENTER)
	_check(not box.visible, "Enter closes it")


## Only the clear that brings home the last shard tells about it.
func _test_unlock_message() -> void:
	print("  -- the unlock message")
	unload_current_scene()
	_progress.clear()
	_progress.mark_shard_obtained("stage_04")
	for run: Array in [["stage_03", false], ["stage_05", true], ["stage_05", false]]:
		var level: Level = load("res://scenes/levels/%s.tscn" % run[0]).instantiate()
		level.intro_dialogue = null
		root.add_child(level)
		current_scene = level
		await process_frame
		level.goal_sequence.orbit_duration = 0.1
		level.goal_sequence.float_duration = 0.1
		if level.goal_sequence is RiftGoalSequence:
			(level.goal_sequence as RiftGoalSequence).tear_duration = 0.1
			(level.goal_sequence as RiftGoalSequence).fly_duration = 0.1
			(level.goal_sequence as RiftGoalSequence).dialogue = null
		level.start_sequence.skip()
		await _until(func() -> bool: return level.state == Level.State.PLAYING)
		for node: Node in level.find_children("*", "Area3D", true, false):
			if node is Coin or node is StarShard:
				node.call("_on_body_entered", level.ball)
		level._on_goal_reached(level.ball)
		await _until(func() -> bool: return level.results_screen._accepts_input)
		_check((level.results_screen.get_node("%UnlockLabel") as Label).visible == run[1], "%s: %s" % [run[0], "shown" if run[1] else "not shown"])
		unload_current_scene()
		await process_frame
	_progress.is_time_attack = true


func _stage_number(stage: StageData) -> int:
	return WorldCatalog.get_stages().find_custom(func(other: StageData) -> bool: return other.id == stage.id)


## A fall and a retry cost HP and time, and go back to the start of the stage.
func _test_clock() -> void:
	print("  -- falls and retries")
	_progress.start_new_run()
	_progress.record_run_time("stage_01", 30.0)
	var level: Level = await _open_stage("res://scenes/levels/stage_04.tscn")
	var timer: LevelTimer = level.level_timer
	_check(timer.get_shown_time() >= 30.0 and timer.get_shown_time() < 31.0, "starts at the time so far")
	for attempt: Callable in [level._on_ball_fell.bind(level.ball), level.retry_from_checkpoint]:
		var before: float = timer.get_shown_time()
		var hp: int = level.health
		attempt.call()
		var steps: int = 0
		while level.state != Level.State.PLAYING or steps == 0:
			await physics_frame
			steps += 1
		_check(level.health == hp - 25, "costs 25 HP (%d left)" % level.health)
		_check(absf(timer.get_shown_time() - before - steps / 60.0) < 0.1, "the clock runs on meanwhile (%.1f s)" % (timer.get_shown_time() - before))
		_check(level.ball.global_position.distance_to(level.spawn_point.global_position) < 0.5, "back at the start")
	var pause: PauseMenu = level.get_node("PauseMenu")
	pause.open()
	var shown: float = timer.get_shown_time()
	for _i in 20:
		await physics_frame
	_check(paused and timer.get_shown_time() == shown, "pausing stops it")
	var restart: Button = pause.get_node("%RestartButton")
	restart.grab_focus()
	_check(restart.text == "Restart Run" and "Stage 1" in (pause.get_node("%HintLabel") as Label).text, "the pause menu restarts the run")
	await _press(KEY_ENTER)
	await _check_new_run(level)


func _test_game_over() -> void:
	print("  -- 0 HP")
	_progress.record_run_time("stage_01", 30.0)
	var level: Level = await _open_stage("res://scenes/levels/stage_03.tscn")
	level.game_over_menu_delay = 0.1
	level._set_health(5)
	level._on_bumped(level.ball)
	_check(level.state == Level.State.GAME_OVER and not level.level_timer.is_running, "ends the run")
	await _until(func() -> bool: return level.game_over_menu._accepts_input)
	_check((level.game_over_menu.get_node("%RetryButton") as Button).text == "Restart Run", "the menu restarts the run")
	var best: float = _progress.get_best_run_time(_progress.selected_character)
	await _press(KEY_ENTER)
	await _check_new_run(level)
	_check(_progress.get_best_run_time(_progress.selected_character) == best, "a lost run isn't recorded")


func _check_new_run(old: Level) -> void:
	_check(await _until(func() -> bool: return current_scene is Level and current_scene != old), "loads a stage")
	var level := current_scene as Level
	_check(level.get_stage_id() == "stage_01" and level.health == level.max_health and level.level_timer.get_shown_time() < 1.0, "stage 1, full HP, clock at zero")
	level.start_sequence.skip()
	_check(await _until(func() -> bool: return level.state == Level.State.PLAYING) and not (level.get_node("TimeAttackDialogue") as DialogueBox).visible, "without the opening message again")


func _open_stage(path: String) -> Level:
	unload_current_scene()
	var level: Level = load(path).instantiate()
	root.add_child(level)
	current_scene = level
	await process_frame
	await process_frame
	level.start_sequence.skip()
	await _until(func() -> bool: return level.state == Level.State.PLAYING)
	return level


func _test_ending() -> void:
	print("  -- the ending")
	unload_current_scene()
	_progress.clear()
	for run: Array in [[30.0, "A", "Run Complete!"], [24.0, "S", "New Record!"], [40.0, "B", "Run Complete!"]]:
		_progress.start_new_run()
		for stage: StageData in WorldCatalog.get_stages():
			_progress.record_run_time(stage.id, run[0])
		_progress.finish_run()
		change_scene_to_file(TimeAttackEnding.RUN_SCENE_PATH)
		await _until(func() -> bool: return current_scene is TimeAttackEnding)
		_check_ending(run[0] * 5.0, run[1], run[2])
		unload_current_scene()
		await process_frame
	_check(_progress.get_best_run_time("") == 120.0, "the fastest run stays the best")

	print("  -- each character's own times and record")
	for run: Array in [["bolt", 24.0, "S"], ["pip", 24.0, "A"], ["pip", 18.0, "S"]]:
		_progress.selected_character = run[0]
		_progress.start_new_run()
		for stage: StageData in WorldCatalog.get_stages():
			_progress.record_run_time(stage.id, run[1])
		_progress.finish_run()
		_check(_progress.is_new_best_run == (run[1] == 18.0), "a record only against the same character")
		_check(StageRank.get_letter(CharacterCatalog.find(run[0]).get_run_rank(_progress.get_run_time())) == run[2], "%s: %.0f s is %s" % [run[0], run[1] * 5.0, run[2]])
	_check(_progress.get_best_run_time("bolt") == 120.0 and _progress.get_best_run_time("pip") == 90.0, "both are kept")
	for size: Vector2i in [Vector2i(1152, 648), Vector2i(1536, 648), Vector2i(1152, 864)]:
		var viewport := SubViewport.new()
		viewport.size = size
		root.add_child(viewport)
		var ending: Node = load(TimeAttackEnding.RUN_SCENE_PATH).instantiate()
		viewport.add_child(ending)
		for _i in 3:
			await process_frame
		var screen := Rect2(Vector2.ZERO, Vector2(size))
		var outside: Array[Node] = ending.find_children("*", "Control", true, false).filter(func(n: Node) -> bool:
			return not screen.encloses((n as Control).get_global_rect()))
		_check(outside.is_empty(), "fits at %s %s" % [size, outside])
		viewport.free()


func _check_ending(total: float, rank: String, title: String) -> void:
	var ending := current_scene as TimeAttackEnding
	_check(ending != null, "Time Attack's own ending")
	var cells: Array = ending.get_node("%Stats").get_children().map(func(n: Node) -> String: return (n as Label).text)
	_check(cells.size() == 14 and cells[10] == "Total" and absf(float(cells[11]) - total) < 5.0, "times and total %s" % [cells])
	_check(cells[13] == Hud.format_time(_progress.get_best_run_time(_progress.selected_character)), "best run")
	_check((ending.get_node("%RankLabel") as Label).text == rank and (ending.get_node("%TitleLabel") as Label).text == title, "%s, %s" % [rank, title])
	_check(not "rimoire" in (ending.get_node("%MessageLabel") as Label).text, "no word about shards")


func _put_ball(level: Level, at: Vector3) -> void:
	level.ball.reset_to(Transform3D(Basis.IDENTITY, at))
	await level.ball.teleported
	for _i in 10:
		await physics_frame


func _leftovers(level: Level) -> Array[Node]:
	return level.find_children("*", "", true, false).filter(func(n: Node) -> bool:
		return n is Collectible or n is StarShard or n is SectionGate or n is Checkpoint)


func _check_lock(is_locked: bool) -> void:
	var title: Node = load(TitleScreen.SCENE_PATH).instantiate()
	root.add_child(title)
	await process_frame
	var button: Button = title.get_node("%TimeAttackButton")
	_check(button.disabled == is_locked and button.text == ("???" if is_locked else "Time Attack")
		and (button.focus_mode == Control.FOCUS_NONE) == is_locked, "%s with %d found" % [button.text, _progress.get_shard_count()])
	title.free()


func _choose_on_title(button_name: String) -> void:
	change_scene_to_file(TitleScreen.SCENE_PATH)
	await _until(func() -> bool: return current_scene is TitleScreen)
	await process_frame
	(current_scene.get_node(button_name) as Button).grab_focus()
	await _press(KEY_ENTER)
	_check(await _until(func() -> bool: return current_scene is CharacterSelect), "leads to the character select")


func _until(condition: Callable) -> bool:
	# Real time, not frames: stages load in the background.
	var give_up_at: int = Time.get_ticks_msec() + 10000
	while Time.get_ticks_msec() < give_up_at:
		if condition.call() and not (root.get_node("Transition") as ScreenTransition).is_playing:
			return true
		await physics_frame
	return false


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
