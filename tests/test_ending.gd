extends SceneTree
## Headless check for the ending: stage 5 leads to it, it adds up times and
## shards, has its own message for finding them all, and goes back to the
## title. Also checks the worlds against the real stages.
## Run: godot --headless --path . --script res://tests/test_ending.gd

const ENDING_PATH := "res://scenes/ui/ending_screen.tscn"
const SIZES: Array[Vector2i] = [Vector2i(1152, 648), Vector2i(1536, 648), Vector2i(1152, 864)]

var _failures: int = 0
var _progress: PlayerProgress


func _initialize() -> void:
	await process_frame  # nothing is in the tree before the first frame
	_progress = root.get_node("GameProgress")
	_progress.clear()

	# 1. The worlds match their stages, and each stage leads to the next.
	for world: WorldData in WorldCatalog.get_playable():
		for i in world.stages.size():
			var stage: StageData = world.stages[i]
			var level: Level = load(stage.scene_path).instantiate()
			var is_last: bool = i == world.stages.size() - 1
			var has_shard: bool = level.find_children("*", "Area3D", true, false).any(func(n: Node) -> bool: return n is StarShard)
			_check(level.get_stage_id() == stage.id and has_shard == stage.has_shard, "%s matches its world" % stage.id)
			var gates: Array[Node] = level.find_children("*", "SectionGate", true, false)
			var checkpoints: Array[Node] = level.find_children("*", "Checkpoint", true, false)
			# No coins can be left behind at a checkpoint. A boss's door blocks the way
			# too, and there are no coins in a chase.
			var barriers: int = gates.size() + level.find_children("*", "BossDoor", true, false).size() + level.find_children("*", "RootGate", true, false).filter(func(n: Node) -> bool: return (n as RootGate).role == RootGate.Role.WAY_OUT).size() + level.find_children("*", "Chase", true, false).size()
			_check(barriers >= checkpoints.size() and gates.all(func(n: Node) -> bool: return (n as SectionGate).section.get_child_count() > 0), "a gate, a boss or a chase before each of its %d checkpoints" % checkpoints.size())
			_check(level.next_level_path == (ENDING_PATH if is_last else world.stages[i + 1].scene_path), "and leads on")
			level.free()

	# 2. Clear stage 5 for real, up to the ending.
	WorldCatalog.folder = "res://tests/one_world"  # however many the game has
	for i in 4:
		_progress.record_time("stage_0%d" % (i + 1), 10.0 * (i + 1))
	_progress.record_rank("stage_01", StageRank.Grade.B)
	_progress.mark_shard_obtained("stage_03")
	change_scene_to_file("res://scenes/levels/stage_05.tscn")
	await _until(func() -> bool: return current_scene is Level)
	var last := current_scene as Level
	last.intro_dialogue = null
	last.goal_sequence.orbit_duration = 0.1
	last.goal_sequence.float_duration = 0.1
	(last.goal_sequence as RiftGoalSequence).tear_duration = 0.1
	(last.goal_sequence as RiftGoalSequence).fly_duration = 0.1
	(last.goal_sequence as RiftGoalSequence).dialogue = null
	last.start_sequence.skip()
	await _until(func() -> bool: return last.state == Level.State.PLAYING)
	for node: Node in last.find_children("*", "Area3D", true, false):
		if node is Coin:
			node.call("_on_body_entered", last.ball)
	last.level_timer.elapsed_time = 50.0
	last._on_goal_reached(last.ball)
	await _until(func() -> bool: return last.results_screen._accepts_input)
	var next: Button = last.results_screen.get_node("%NextButton")
	_check(next.visible and next.text == "Continue" and next.has_focus(), "the last stage's results offer Continue")
	await _press(KEY_ENTER)
	_check(await _until(func() -> bool: return current_scene is EndingScreen), "which opens the ending")
	_check((root.get_node("Transition/Panels") as Control).visible, "with the slanted panels")

	# 3. Its figures.
	var ending := current_scene as EndingScreen
	var cells: PackedStringArray = _cells(ending)
	_check(cells.size() == 24 and cells[0] == "Stage 1" and cells[1] == "10.00" and cells[2] == "B" and cells[3] == "", "a row per stage")
	_check(cells[6] == "-" and cells[18] == "S", "ranks, the one just earned included")
	_check(cells[11] == "Shard" and cells[15] == "Missing", "shards found and missing")
	_check(cells[21].begins_with("150.") and cells[23] == "1 / 3", "totals (%s, %s)" % [cells[21], cells[23]])
	_check("2 Star Shards" in _label(ending, "MessageLabel"), "tells how many are missing")
	var character: BallCharacter = ending.get_node("%Ball/Character")
	await _wait_physics(10)
	_check(character.get_current_animation() == BallCharacter.ANIM_CELEBRATE, "the character celebrates")
	_check((ending.get_node("%Ball") as Node3D).global_position.is_equal_approx(Vector3(0.0, 0.75, 0.0)), "and stays put")
	var fanfare: AudioStreamPlayer = ending.get_node("FanfarePlayer")
	_check(fanfare.playing and fanfare.stream == ending.fanfare, "the fanfare plays")
	await _press(KEY_ENTER)
	_check(current_scene == ending, "a stray press while it fades in does nothing")
	await _until(func() -> bool: return ending._accepts_input)
	_check((ending.get_node("%TitleButton") as Button).has_focus() and not (ending.get_node("%NextButton") as Button).visible, "Back to title is selected, the only button")
	await _press(KEY_ENTER)
	_check(await _until(func() -> bool: return current_scene is TitleScreen), "and goes there")
	_check((root.get_node("Transition/Circle") as Control).visible, "with the circle")
	unload_current_scene()

	# 4. One missing, everything found, and nothing at all.
	_progress.mark_shard_obtained("stage_04")
	_check("one Star Shard is" in await _message(), "one missing")
	_progress.mark_shard_obtained("stage_05")
	_check("every Star Shard" in await _message("Perfect!"), "all found: its own message")
	_progress.clear()
	_check("3 Star Shards" in await _message(), "opens without any progress too")

	await _test_layout()
	for _i in 10:
		await process_frame  # let sounds finish releasing before quitting
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _message(title: String = "Congratulations!") -> String:
	var ending: EndingScreen = load(ENDING_PATH).instantiate()
	root.add_child(ending)
	await process_frame
	_check(_label(ending, "TitleLabel") == title, "title: %s" % title)
	var text: String = _label(ending, "MessageLabel")
	ending.free()
	return text


func _test_layout() -> void:
	for size: Vector2i in SIZES:
		var viewport := SubViewport.new()
		viewport.size = size
		root.add_child(viewport)
		var ending: Node = load(ENDING_PATH).instantiate()
		viewport.add_child(ending)
		for _i in 3:
			await process_frame
		var screen := Rect2(Vector2.ZERO, Vector2(size))
		var outside: Array[Node] = ending.find_children("*", "Control", true, false).filter(func(n: Node) -> bool:
			return not screen.encloses((n as Control).get_global_rect()))
		_check(outside.is_empty(), "fits at %s %s" % [size, outside])
		var ball_x: float = viewport.get_camera_3d().unproject_position((ending.get_node("%Ball") as Node3D).global_position + Vector3.RIGHT * 0.8).x
		_check(ball_x < (ending.get_node("%Panel") as Control).global_position.x, "the ball isn't behind the panel")
		viewport.free()


func _cells(ending: EndingScreen) -> PackedStringArray:
	var texts := PackedStringArray()
	for cell: Node in ending.get_node("%Stats").get_children():
		texts.append((cell as Label).text)
	return texts


func _label(ending: EndingScreen, node_name: String) -> String:
	return (ending.get_node("%" + node_name) as Label).text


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


func _wait_physics(frames: int) -> void:
	for _i in frames:
		await physics_frame


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
