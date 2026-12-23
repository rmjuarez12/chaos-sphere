extends SceneTree
## Headless check for the results screen: comes up after the goal celebration
## with the right figures, replays with the HP the stage was entered with,
## leads on to the next stage, and fits the screen.
## Run: godot --headless --path . --script res://tests/test_results_screen.gd

const Stages := preload("res://tests/stage_fixtures.gd")
const RESULTS_SCREEN := preload("res://scenes/ui/results_screen.tscn")
const SIZES: Array[Vector2i] = [Vector2i(1152, 648), Vector2i(1536, 648), Vector2i(1152, 864)]

var _failures: int = 0
var _level: Level
var _screen: ResultsScreen
var _respawns: int = 0


func _initialize() -> void:
	await process_frame  # nothing is in the tree before the first frame
	var progress: PlayerProgress = root.get_node("GameProgress")
	progress.clear()
	progress.carried_health = 80  # as if coming from an earlier stage
	_level = Stages.coins()
	_level.next_level_path = "res://scenes/levels/stage_02.tscn"
	_level.s_rank_time = 20.0  # A up to 28 s, B up to 40 s
	_level.goal_sequence.orbit_duration = 0.2
	_level.goal_sequence.float_duration = 0.2
	_level.ball_respawned.connect(func() -> void: _respawns += 1)
	_screen = RESULTS_SCREEN.instantiate()
	_level.add_child(_screen)
	_level.results_screen = _screen
	root.add_child(_level)
	current_scene = _level
	await _wait_physics(10)
	var next: Button = _screen.get_node("%NextButton")
	var replay: Button = _screen.get_node("%ReplayButton")
	var hud: Hud = _level.get_node("Hud")

	# 1. First clear: without the shard, some HP lost.
	_level._set_health(60)
	await _clear(false, 30.0)
	_check(_screen.visible and not _screen._accepts_input, "comes up after the celebration")
	await _press(KEY_ENTER)
	_check(_screen.is_open, "a stray press while it fades in does nothing")
	await _until_ready()
	_check(next.has_focus() and not hud.visible, "Next is selected, the HUD is hidden")
	_check(_is_marked(next), "and highlighted")
	_check(_text("TimeValue").begins_with("30.0"), "time taken (%s)" % _text("TimeValue"))
	_check(_text("BestValue") == _text("TimeValue"), "a first clear is the best, not a new best")
	_check(_text("HealthValue") == "60  +25" and _text("ShardValue") == "Not Found", "HP, those recovered, and missed shard")
	_check(_grades() == ["B", "S", "A"], "B for time, S for no damage: A %s" % [_grades()])
	_check(_text("BestRankLabel") == "Best: A", "a first rank is the best, not a new best")
	await _press(KEY_ESCAPE)
	_check(_screen.is_open and not paused, "Esc doesn't close or pause it")

	# 2. Replay: everything back, with the HP the stage was entered with.
	await _press(KEY_DOWN)
	_check(replay.has_focus() and "(80)" in _text("HintLabel"), "down selects Replay, which tells the HP")
	_check(_is_marked(replay), "with the highlight")
	await _replay()
	_check(hud.visible and not _screen.visible and _level.state == Level.State.PLAYING, "Replay closes it and starts over")
	_check(_level.health == 80 and _level.coins_collected == 0, "with the HP it was entered with (%d)" % _level.health)

	# 3. HP recovered on the way don't add up over replays.
	_level._set_health(95)
	_check(_level.level_timer.elapsed_time < 0.5, "and its time from zero")
	await _clear(true, 20.0)
	await _until_ready()
	_check(_text("HealthValue") == "95  +5" and _text("ShardValue") == "New!", "second clear: only up to full, new shard")
	_check(_text("BestValue").ends_with("New!"), "faster time (%s)" % _text("BestValue"))
	_check(_grades() == ["S", "S", "S"] and _text("BestRankLabel") == "New Best!", "fast and unhurt: a new best S %s" % [_grades()])
	_check(progress.carried_health == 100, "Next would carry them over")
	await _press(KEY_DOWN)
	await _replay()
	_check(_level.health == 80, "but a replay takes them back (%d)" % _level.health)

	# 4. A slower time doesn't replace the best one.
	# A retry resets the clock, but not the time taken.
	_level.level_timer.elapsed_time = 40.5
	var before: int = _respawns
	_level.retry_from_checkpoint()
	for _i in 200:
		if _respawns > before:
			break
		await physics_frame
	_check(_level.level_timer.elapsed_time >= 40.0 and _level.level_timer.time_remaining > 59.0, "time taken goes on after a retry")
	_level._set_health(40)
	await _clear(false, _level.level_timer.elapsed_time)
	await _until_ready()
	_check(_text("BestValue").begins_with("20.0") and _text("TimeValue").begins_with("40."), "best stays (%s)" % _text("BestValue"))
	_check(_text("DamageValue") == "25" and _grades() == ["C", "A", "B"], "the retry counts as damage %s" % [_grades()])
	_check(_text("BestRankLabel") == "Best: S" and progress.get_best_rank(_level.get_stage_id()) == StageRank.Grade.S, "the best rank stays")
	_check(_text("ShardValue") == "Obtained", "shard stays obtained")

	# 5. Next stage, with the HP of the last clear.
	_level.tree_exited.connect(func() -> void: _level = null)
	await _press(KEY_ENTER)
	var transition: ScreenTransition = root.get_node("Transition")
	var give_up_at: int = Time.get_ticks_msec() + 10000
	while Time.get_ticks_msec() < give_up_at:
		if current_scene is Level and current_scene != _level and not transition.is_playing:
			break
		await process_frame
	var next_level := current_scene as Level
	_check(next_level != null and next_level.get_stage_id() == "stage_02", "Next loads the next stage")
	_check((root.get_node("Transition/Circle") as Control).visible, "with the circle")
	_check(next_level != null and next_level.health == 65, "with the HP left and those recovered")
	unload_current_scene()

	_test_grades()
	await _test_layout()
	_test_stages()
	for _i in 10:
		await process_frame  # let sounds finish releasing before quitting
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


## Everything shown, then the shortest version (no next stage, clock or shard).
func _test_layout() -> void:
	var full := StageResults.new()
	full.time = 123.45
	full.best_time = 123.45
	full.is_new_best = true
	full.damage = 125
	full.time_grade = StageRank.Grade.S
	full.damage_grade = StageRank.Grade.C
	full.rank = StageRank.Grade.B
	full.best_rank = StageRank.Grade.B
	full.is_new_best_rank = true
	full.health = 75
	full.health_bonus = 25
	full.replay_health = 100
	full.shard = StageResults.Shard.MISSED
	full.has_unlocked_time_attack = true
	full.has_next_stage = true
	for size: Vector2i in SIZES:
		for results: StageResults in [full, StageResults.new()]:
			var viewport := SubViewport.new()
			viewport.size = size
			root.add_child(viewport)
			var screen: ResultsScreen = RESULTS_SCREEN.instantiate()
			screen.fade_duration = 0.05
			viewport.add_child(screen)
			screen.ask(results)
			for _i in 10:
				await process_frame
			var rect: Rect2 = (screen.get_node("%Panel") as Control).get_global_rect()
			_check(Rect2(Vector2.ZERO, Vector2(size)).encloses(rect), "fits at %s (%s)" % [size, rect])
			_check(viewport.gui_get_focus_owner() == screen.get_node("%NextButton" if results.has_next_stage else "%ReplayButton"), "a button is selected")
			viewport.free()


func _test_grades() -> void:
	var limits: Array = [10.0, 10.01, 30.0, 60.0, 60.01].map(func(v: float) -> String: return StageRank.get_letter(StageRank.rate(v, 10.0, 30.0, 60.0)))
	_check(limits == ["S", "A", "A", "B", "C"], "limits belong to the better grade %s" % [limits])
	_check(StageRank.combine(StageRank.Grade.S, StageRank.Grade.A) == StageRank.Grade.A, "S takes an S in both")
	_check(StageRank.combine(StageRank.Grade.S, StageRank.Grade.C) == StageRank.Grade.B, "one bad grade costs two ranks")
	_check(StageRank.combine(StageRank.Grade.NONE, StageRank.Grade.S) == StageRank.Grade.S, "without an S time only the damage counts")


func _test_stages() -> void:
	for number in range(1, 6):
		var level: Level = load("res://scenes/levels/stage_%02d.tscn" % number).instantiate()
		_check(level.s_rank_time > 0.0 and level.s_rank_time * level.a_rank_time_factor < level.level_timer.time_limit, "stage %d has an S time" % number)
		_check(level.get("results_screen") != null and level.get_node_or_null("ResultsScreen") != null, "stage %d has it" % number)
		level.free()


func _clear(with_shard: bool, time_taken: float) -> void:
	for node: Node in _level.find_children("*", "Area3D", true, false):
		if node is Coin or (with_shard and node is StarShard):
			node.call("_on_body_entered", _level.ball)
	_level.level_timer.elapsed_time = time_taken
	_level._on_goal_reached(_level.ball)
	for _i in 200:
		if _screen.is_open:
			break
		await physics_frame


func _until_ready() -> void:
	for _i in 100:
		if _screen._accepts_input:
			break
		await process_frame


func _replay() -> void:
	var before: int = _respawns
	await _press(KEY_ENTER)
	for _i in 200:
		if _respawns > before:
			break
		await physics_frame
	await _wait_physics(3)


## Shown for the time, the damage and the whole stage.
func _grades() -> Array:
	return [_text("TimeGrade"), _text("DamageGrade"), _text("RankLabel")]


## The highlight is behind this button.
func _is_marked(button: Button) -> bool:
	var cursor: MenuCursor = _screen.get_node("%Cursor")
	return cursor.visible and is_equal_approx(cursor.global_position.y, button.global_position.y) and is_equal_approx(cursor.size.y, button.size.y)


func _text(node_name: String) -> String:
	return (_screen.get_node("%" + node_name) as Label).text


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
