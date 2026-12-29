extends SceneTree
## Headless check for the worlds: clearing one opens the next, the stage select
## switches between them, each has its own ending and Time Attack, and one
## without stages is coming soon. Uses the worlds in tests/worlds: stages 1 and 3,
## then 2, 4 and 5, then an empty one.
## Run: godot --headless --path . --script res://tests/test_worlds.gd

const TEST_FOLDER := "res://tests/worlds"
const SIZES: Array[Vector2i] = [Vector2i(1152, 648), Vector2i(1536, 648), Vector2i(1152, 864)]

var _failures: int = 0
var _progress: PlayerProgress


func _initialize() -> void:
	await process_frame  # nothing is in the tree before the first frame
	_progress = root.get_node("GameProgress")
	_progress.clear()
	_test_files()
	WorldCatalog.folder = TEST_FOLDER
	_test_unlocking()
	await _test_stage_select()
	await _test_world_ending()
	await _test_time_attack()
	await _test_music()

	_progress.clear()
	for _i in 10:
		await process_frame  # let sounds finish releasing before quitting
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _test_files() -> void:
	print("  -- the game's own worlds")
	var worlds: Array[WorldData] = WorldCatalog.get_all()
	_check(worlds.size() >= 2 and worlds[0].id == PlayerProgress.FIRST_WORLD and worlds[0].stages.size() == 5, "World 1 with five stages")
	var stage_ids: Dictionary[String, bool] = {}
	for i in worlds.size():
		_check(worlds[i].number == i + 1 and WorldCatalog.get_all().filter(func(w: WorldData) -> bool: return w.id == worlds[i].id).size() == 1, "%s: next number, own id" % worlds[i].get_title())
		for stage: StageData in worlds[i].stages:
			_check(not stage_ids.has(stage.id), "%s is in one world only" % stage.id)
			stage_ids[stage.id] = true
	var known: Array[int] = []
	for world: WorldData in worlds:
		var motifs: Dictionary[int, bool] = {}
		for stage: StageData in world.stages:
			_collect_motifs(stage.scene_path, motifs, {})
		_check(motifs.size() == 1 and not known.has(motifs.keys()[0]), "%s: the same picture on all of its floors, and its own (%s)" % [world.get_title(), motifs.keys()])
		known.append_array(motifs.keys())


## The pictures on the tiles of every floor and platform a scene uses.
func _collect_motifs(path: String, motifs: Dictionary[int, bool], seen: Dictionary[String, bool]) -> void:
	for dependency: String in ResourceLoader.get_dependencies(path):
		var file: String = dependency.get_slice("::", 2) if "::" in dependency else dependency
		if seen.has(file) or not (file.ends_with(".tscn") or file.ends_with(".tres")) or "/ui/" in file or "/levels/" in file:
			continue
		seen[file] = true
		var material: ShaderMaterial = null
		if "/materials/" in file:
			material = load(file) as ShaderMaterial
		if material != null and material.shader.resource_path.ends_with("ornate_floor.gdshader"):
			motifs[material.get_shader_parameter(&"motif")] = true
		_collect_motifs(file, motifs, seen)


func _test_unlocking() -> void:
	print("  -- unlocking")
	_check(_unlocked() == [true, false, false, false, false], "only the first stage at first")
	_progress.record_time("stage_01", 10.0)
	_check(_unlocked() == [true, true, false, false, false], "World 2 waits for all of World 1")
	_progress.record_time("stage_03", 10.0)
	_check(_unlocked() == [true, true, true, false, false], "the last stage of World 1 opens World 2")
	var first: WorldData = WorldCatalog.find("world_1")
	var second: WorldData = WorldCatalog.get_next(first)
	_check(second.id == "world_2" and WorldCatalog.get_next(second) == null, "one coming soon doesn't count as the next")
	_check(WorldCatalog.find_with_stage("stage_04").id == "world_2" and WorldCatalog.find_with_stage("nowhere") == null, "stages know their world")
	_check(not WorldCatalog.is_time_attack_unlocked(WorldCatalog.get_all()[2], _progress), "no Time Attack without stages")


func _test_stage_select() -> void:
	print("  -- the stage select")
	_progress.clear()
	_progress.record_time("stage_01", 10.0)
	var select: StageSelect = await _open_select()
	_check(_title(select) == "World 1: First Test" and _row(select, 2).has_focus(), "opens on the world to go on with")
	await _press(KEY_LEFT)
	_check(_title(select) == "World 1: First Test" and _row(select, 2).has_focus(), "nothing before it")
	await _press(KEY_RIGHT)
	_check(_title(select) == "World 2: Second Test" and select.get_node("%Rows").get_child_count() == 4, "right goes to World 2 and its stages")
	_check(_row(select, 1).disabled and root.gui_get_focus_owner() == null, "all locked")
	_check(await _until(func() -> bool: return select._backdrop.name == "Stage02"), "with a look at its first stage")
	await _press(KEY_ENTER)
	_check(not select._is_leaving, "Enter does nothing there")
	await _press(KEY_RIGHT)
	_check(_title(select) == "World 3" and _message(select) == "Coming soon!", "World 3 is coming soon")
	await _press(KEY_RIGHT)
	_check(_title(select) == "World 3", "nothing after it")
	await _click(select.get_node("%WorldSwitcher"), 0.0)
	_check(_title(select) == "World 2: Second Test", "clicking the left arrow goes back")
	await _click(select.get_node("%WorldSwitcher"), 1.0)
	_check(_title(select) == "World 3", "the right one on")
	await _press(KEY_LEFT)
	await _press(KEY_LEFT)
	_check(_row(select, 2).has_focus() and _message(select).is_empty(), "back in World 1 a stage is selected again")

	_progress.record_time("stage_03", 10.0)
	select = await _open_select()
	_check(_title(select) == "World 2: Second Test" and _row(select, 1).has_focus(), "with World 1 cleared, it opens on World 2")
	_progress.carried_health = 9
	await _press(KEY_ENTER)
	_check(await _until(func() -> bool: return current_scene is Level), "and starts its first stage")
	var level := current_scene as Level
	_check(level.get_stage_id() == "stage_02" and level.health == level.max_health and _progress.current_world == "world_2", "full health, in World 2")
	unload_current_scene()

	for size: Vector2i in SIZES:
		for index: int in 3:
			var viewport: SubViewport = await _show_at(size, StageSelect.SCENE_PATH)
			var shown: StageSelect = viewport.get_child(0)
			shown._world_index = index
			shown._show_world()
			for _i in 3:
				await process_frame
			_check_fits(viewport, "World %d" % (index + 1))
			var panel: Rect2 = (shown.get_node("%Panel") as Control).get_global_rect()
			_check(not panel.intersects((shown.get_node("%BackButton") as Control).get_global_rect())
				and not panel.intersects((shown.get_node("%TitleLabel") as Control).get_global_rect()), "nothing overlaps")
			viewport.free()


func _test_world_ending() -> void:
	print("  -- a world's ending")
	_progress.clear()
	_progress.record_time("stage_01", 10.0)
	_progress.record_time("stage_03", 20.0)
	_progress.current_world = "world_1"
	_progress.carried_health = 9
	var ending: EndingScreen = await _open_ending(EndingScreen.SCENE_PATH)
	_check(_text(ending, "TitleLabel") == "World 1 Clear!" and "one Star Shard" in _text(ending, "MessageLabel"), "World 1's own title and shards")
	var cells: Array = ending.get_node("%Stats").get_children().map(func(n: Node) -> String: return (n as Label).text)
	_check(cells.size() == 12 and cells[9] == "30.00" and cells[11] == "0 / 1", "only its own stages %s" % [cells])
	var next: Button = ending.get_node("%NextButton")
	_check(next.visible and next.text == "Go to World 2" and next.has_focus(), "offers World 2")
	await _press(KEY_DOWN)
	_check((ending.get_node("%TitleButton") as Button).has_focus() and not (next.get_node("Highlight") as Control).visible, "or the title")
	await _press(KEY_UP)
	await _press(KEY_ENTER)
	_check(await _until(func() -> bool: return current_scene is Level), "goes on")
	var level := current_scene as Level
	_check(level.get_stage_id() == "stage_02" and level.health == level.max_health, "to World 2's first stage with full health")
	unload_current_scene()
	_progress.current_world = "world_1"
	for size: Vector2i in SIZES:
		var viewport: SubViewport = await _show_at(size, EndingScreen.SCENE_PATH)
		_check_fits(viewport, "the ending")
		viewport.free()

	_progress.mark_shard_obtained("stage_03")
	ending = await _open_ending(EndingScreen.SCENE_PATH)
	_check("every Star Shard" in _text(ending, "MessageLabel"), "all shards of the world found")
	_progress.current_world = "world_2"
	ending = await _open_ending(EndingScreen.SCENE_PATH)
	_check(_text(ending, "TitleLabel") == "Congratulations!" and not (ending.get_node("%NextButton") as Button).visible, "the last world gets the game's ending")
	_check("2 Star Shards" in _text(ending, "MessageLabel"), "with the shards missing in the whole game")
	unload_current_scene()


func _test_time_attack() -> void:
	print("  -- Time Attack")
	_progress.clear()
	_progress.selected_character = "pip"
	_progress.is_time_attack = true
	_progress.mark_shard_obtained("stage_04")
	_progress.mark_shard_obtained("stage_05")
	await _choose_character()
	_check(await _until(func() -> bool: return current_scene is Level) and (current_scene as Level).get_stage_id() == "stage_02", "only World 2 is open: goes straight there")
	var level := current_scene as Level
	_progress.record_run_time("stage_02", 40.0)
	_progress.record_run_time("stage_04", 50.0)
	_progress.finish_run()
	_check(_progress.get_best_run_time("pip", "world_2") == 90.0 and _progress.get_best_run_time("pip", "world_1") < 0.0, "a record for that world only")
	await _open_ending(TimeAttackEnding.RUN_SCENE_PATH)
	var ending := current_scene as TimeAttackEnding
	_check(ending.get_node("%Stats").get_child_count() == 10 and not (ending.get_node("%NextButton") as Button).visible, "its ending has World 2's stages and no next world")
	_progress.start_new_run()

	var select: StageSelect = await _open_select()
	_check(_title(select) == "World 2: Second Test" and _text(select, "TitleLabel") == "Choose a World", "the choice opens on the world last played")
	_check(_row(select, 1).text == "Start Run" and _texts(_row(select, 1)) == [Hud.format_time(90.0), "S"], "its best run %s" % [_texts(_row(select, 1))])
	await _press(KEY_LEFT)
	_check("Find every Star Shard" in _message(select), "World 1 is still locked")
	unload_current_scene()

	_progress.mark_shard_obtained("stage_03")
	await _choose_character()
	_check(await _until(func() -> bool: return current_scene is StageSelect), "two worlds open: there's a choice")
	select = current_scene as StageSelect
	await _press(KEY_LEFT)
	_check(_texts(_row(select, 1)) == ["--.--", "-"] and _row(select, 1).has_focus(), "World 1 has no run yet")
	await _press(KEY_ENTER)
	await _until(func() -> bool: return current_scene is Level)
	level = current_scene as Level
	_check(level.get_stage_id() == "stage_01" and level.is_time_attack(), "starts its run")
	unload_current_scene()

	level = load("res://scenes/levels/stage_04.tscn").instantiate()
	root.add_child(level)
	current_scene = level
	await process_frame
	level.restart_run()
	_check(await _until(func() -> bool: return current_scene is Level and current_scene != level) and (current_scene as Level).get_stage_id() == "stage_02", "restarting goes to the world's own first stage")
	unload_current_scene()
	_progress.is_time_attack = false


func _test_music() -> void:
	print("  -- music")
	var music: GameMusic = root.get_node("MusicAudio")
	music._switch_to(GameMusic.Track.STAGE)
	await _until(func() -> bool: return not music._is_switching)
	_check(music._player.stream == music.stage_music, "the usual one")
	music._switch_to(GameMusic.Track.STAGE, music.ending_music)
	await _until(func() -> bool: return not music._is_switching)
	_check(music._player.stream == music.ending_music, "a world's own replaces it")
	music._switch_to(GameMusic.Track.NONE)
	await _until(func() -> bool: return not music._is_switching)


func _open_select() -> StageSelect:
	unload_current_scene()
	change_scene_to_file(StageSelect.SCENE_PATH)
	await _until(func() -> bool: return current_scene is StageSelect)
	await process_frame
	return current_scene as StageSelect


func _open_ending(path: String) -> EndingScreen:
	unload_current_scene()
	change_scene_to_file(path)
	await _until(func() -> bool: return current_scene is EndingScreen and (current_scene as EndingScreen)._accepts_input)
	return current_scene as EndingScreen


func _choose_character() -> void:
	unload_current_scene()
	change_scene_to_file(CharacterSelect.SCENE_PATH)
	await _until(func() -> bool: return current_scene is CharacterSelect)
	await process_frame
	await _press(KEY_ENTER)


func _show_at(size: Vector2i, path: String) -> SubViewport:
	var viewport := SubViewport.new()
	viewport.size = size
	root.add_child(viewport)
	viewport.add_child(load(path).instantiate())
	for _i in 3:
		await process_frame
	return viewport


func _check_fits(viewport: SubViewport, label: String) -> void:
	var screen := Rect2(Vector2.ZERO, Vector2(viewport.size))
	var outside: Array[Node] = viewport.find_children("*", "Control", true, false).filter(func(n: Node) -> bool:
		return (n as Control).is_visible_in_tree() and not screen.encloses((n as Control).get_global_rect()))
	_check(outside.is_empty(), "%s fits at %s %s" % [label, viewport.size, outside])


func _unlocked() -> Array:
	return Array(WorldCatalog.get_stages()).map(func(stage: StageData) -> bool: return WorldCatalog.is_unlocked(stage.id, _progress))


## Row 0 is the header.
func _row(select: StageSelect, number: int) -> Button:
	return select.get_node("%Rows").get_child(number) as Button


func _texts(row: Button) -> Array:
	return row.get_children().filter(func(n: Node) -> bool: return n is Label).map(func(n: Label) -> String: return n.text)


func _title(select: StageSelect) -> String:
	return (select.get_node("%WorldSwitcher/Label") as Label).text


func _message(select: StageSelect) -> String:
	var label: Label = select.get_node("%MessageLabel")
	return label.text if label.visible else ""


func _text(screen: Node, node_name: String) -> String:
	return (screen.get_node("%" + node_name) as Label).text


func _until(condition: Callable) -> bool:
	# Real time, not frames: stages load in the background.
	var give_up_at: int = Time.get_ticks_msec() + 10000
	while Time.get_ticks_msec() < give_up_at:
		if condition.call() and not (root.get_node("Transition") as ScreenTransition).is_playing:
			return true
		await physics_frame
	return false


## `side`: 0 = left edge, 1 = right edge.
func _click(control: Control, side: float) -> void:
	var rect: Rect2 = control.get_global_rect()
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = Vector2(lerpf(rect.position.x + 25.0, rect.end.x - 25.0, side), rect.get_center().y)
		event.global_position = event.position
		event.pressed = pressed
		root.push_input(event, true)
		await process_frame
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
