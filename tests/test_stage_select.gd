extends SceneTree
## Headless check for the stage select: it comes up once stage 2 is unlocked,
## clearing a stage unlocks the next one, and the chosen one starts with full
## health.
## Run: godot --headless --path . --script res://tests/test_stage_select.gd

const SIZES: Array[Vector2i] = [Vector2i(1152, 648), Vector2i(1536, 648), Vector2i(1152, 864)]

var _failures: int = 0
var _progress: PlayerProgress


func _initialize() -> void:
	await process_frame  # nothing is in the tree before the first frame
	_progress = root.get_node("GameProgress")
	WorldCatalog.folder = "res://tests/one_world"  # however many the game has
	_progress.clear()

	print("  -- unlocking")
	_check(_unlocked() == [true, false, false, false, false], "only stage 1 at first")
	_progress.record_time("stage_01", 18.42)
	_progress.record_time("stage_02", 39.1)
	_progress.record_rank("stage_01", StageRank.Grade.A)
	_check(_unlocked() == [true, true, true, false, false], "clearing a stage unlocks the next one")

	print("  -- the screen")
	_progress.mark_shard_obtained("stage_03")
	change_scene_to_file(CharacterSelect.SCENE_PATH)
	await _until(func() -> bool: return current_scene is CharacterSelect)
	await process_frame
	await _press(KEY_ENTER)
	_check(await _until(func() -> bool: return current_scene is StageSelect), "comes after the character select")
	var select := current_scene as StageSelect
	_check(_row(select, 3).has_focus(), "the next stage to clear is selected")
	_check(_texts(_row(select, 1)) == ["18.42", "A"], "stage 1: time, rank, no shard")
	_check(_texts(_row(select, 3)) == ["--.--", "-", "Found"], "stage 3: no time or rank yet, shard found")
	_check(_texts(_row(select, 4)) == ["Locked"] and _row(select, 4).disabled, "stage 4 is locked")
	_check(root.get_viewport().get_camera_3d() == select.get_node("%Camera3D"), "seen by its own camera")
	var sky: Environment = root.world_3d.environment
	_check(sky != null and sky.resource_path == "res://resources/skies/stage_03.tres", "under the stage's own sky")
	var leftovers: Array[Node] = select.find_children("*", "", true, false).filter(func(n: Node) -> bool:
		return n is Level or n is Ball or n is Hud or n is PauseMenu or n is HealthItem or n is StarShard)
	_check(leftovers.is_empty(), "the stage behind it is scenery only %s" % [leftovers])
	var backdrop: Node = select._backdrop
	await _press(KEY_DOWN)
	_check(root.gui_get_focus_owner() == _row(select, 3), "down doesn't reach a locked stage")
	await _press(KEY_UP)
	_check(_row(select, 2).has_focus() and select._backdrop == backdrop, "up selects stage 2, the old one stays until it's ready")
	_check(await _until(func() -> bool: return select._backdrop != backdrop), "then it's shown")
	_check(select._backdrop.name == "Stage02" and select._backdrop.visible and select._backdrop.can_process(), "stage 2, up and running")
	_check(root.world_3d.environment.resource_path == "res://resources/skies/stage_02.tres", "under its own sky")
	backdrop = select._backdrop
	await _press(KEY_DOWN)
	await _press(KEY_UP)
	_check(not await _until(func() -> bool: return select._backdrop != backdrop, 1000), "a quick look elsewhere changes nothing")
	_check(select.get_children().filter(func(n: Node) -> bool: return n.name.begins_with("Stage")).size() == 1, "in place of the other")

	print("  -- back and forth")
	await _press(KEY_ESCAPE)
	_check(await _until(func() -> bool: return current_scene is CharacterSelect), "Esc goes back to the character select")
	await _press(KEY_ENTER)
	await _until(func() -> bool: return current_scene is StageSelect)
	_progress.carried_health = 9
	await _press(KEY_UP)
	await _press(KEY_ENTER)
	_check(await _until(func() -> bool: return current_scene is Level), "choosing a stage starts it")
	var level := current_scene as Level
	_check(level.get_stage_id() == "stage_02" and level.health == level.max_health, "stage 2, full health")
	unload_current_scene()

	for number: int in [3, 4, 5]:
		_progress.record_time("stage_0%d" % number, 50.0)
	change_scene_to_file(StageSelect.SCENE_PATH)
	await _until(func() -> bool: return current_scene is StageSelect)
	await process_frame
	_check(_unlocked() == [true, true, true, true, true] and _row(current_scene as StageSelect, 1).has_focus(), "all cleared: starts on stage 1")
	unload_current_scene()

	await _test_layout()
	_progress.clear()
	for _i in 10:
		await process_frame  # let sounds finish releasing before quitting
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _test_layout() -> void:
	for size: Vector2i in SIZES:
		var viewport := SubViewport.new()
		viewport.size = size
		root.add_child(viewport)
		var select: Node = load(StageSelect.SCENE_PATH).instantiate()
		viewport.add_child(select)
		for _i in 3:
			await process_frame
		var screen := Rect2(Vector2.ZERO, Vector2(size))
		var outside: Array[Node] = select.find_children("*", "Control", true, false).filter(func(n: Node) -> bool:
			return not screen.encloses((n as Control).get_global_rect()))
		_check(outside.is_empty(), "fits at %s %s" % [size, outside])
		var panel: Rect2 = (select.get_node("%Panel") as Control).get_global_rect()
		_check(not panel.intersects((select.get_node("%BackButton") as Control).get_global_rect())
			and not panel.intersects((select.get_node("%TitleLabel") as Control).get_global_rect()), "nothing overlaps")
		viewport.free()


func _unlocked() -> Array:
	return Array(WorldCatalog.get_stages()).map(func(stage: StageData) -> bool: return WorldCatalog.is_unlocked(stage.id, _progress))


## Row 0 is the header.
func _row(select: StageSelect, number: int) -> Button:
	return select.get_node("%Rows").get_child(number) as Button


func _texts(row: Button) -> Array:
	return row.get_children().filter(func(n: Node) -> bool: return n is Label).map(func(n: Label) -> String: return n.text)


func _until(condition: Callable, most_msec: int = 10000) -> bool:
	# Real time, not frames: stages load in the background.
	var give_up_at: int = Time.get_ticks_msec() + most_msec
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
