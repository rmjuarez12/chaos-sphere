extends SceneTree
## Headless check for the characters and their select screen: every character
## file is complete, the screen shows whoever is selected, the choice rides in
## the ball, and going back works.
## Run: godot --headless --path . --script res://tests/test_character_select.gd

const Stages := preload("res://tests/stage_fixtures.gd")
const SIZES: Array[Vector2i] = [Vector2i(1152, 648), Vector2i(1536, 648), Vector2i(1152, 864)]
const CLIPS: Array[StringName] = [BallCharacter.ANIM_IDLE, BallCharacter.ANIM_RUN, BallCharacter.ANIM_AIR,
	BallCharacter.ANIM_ROLL, BallCharacter.ANIM_CELEBRATE, BallCharacter.ANIM_PANIC]

var _failures: int = 0
var _progress: PlayerProgress


func _initialize() -> void:
	await process_frame  # nothing is in the tree before the first frame
	_progress = root.get_node("GameProgress")
	_progress.clear()

	# 1. The character files.
	var characters: Array[CharacterData] = CharacterCatalog.get_all()
	_check(characters.size() >= 2, "%d characters" % characters.size())
	var ids: Dictionary[String, bool] = {}
	for character: CharacterData in characters:
		_check(not character.id.is_empty() and not ids.has(character.id) and not character.display_name.is_empty(), "%s: own id and name" % character.id)
		ids[character.id] = true
		if character.model == null:
			continue
		var model: Node = character.model.instantiate()
		var player: AnimationPlayer = CharacterData.find_animation_player(model)
		_check(player != null and CLIPS.all(func(clip: StringName) -> bool: return player.has_animation(clip)), "%s: has every clip" % character.id)
		_check(_unweighted_vertices(model) == 0, "%s: every vertex follows a bone" % character.id)
		model.free()

	# 2. The screen follows the selection.
	var select: CharacterSelect = await _open()
	var roster: Node = select.get_node("%Roster")
	_check(roster.get_child_count() == characters.size(), "a portrait for each")
	_check((roster.get_child(0) as Button).has_focus() and _shows(select, characters[0]), "the first one is selected and shown")
	await _press(KEY_RIGHT)
	_check((roster.get_child(1) as Button).has_focus() and _shows(select, characters[1]), "right shows the next one")
	await _press(KEY_UP)
	_check((roster.get_child(0) as Button).has_focus(), "up goes back")
	await _press(KEY_DOWN)
	_check((roster.get_child(1) as Button).has_focus() and _shows(select, characters[1]), "down works like right")
	_check(characters.all(func(c: CharacterData) -> bool: return c.badge != null and c.badge_selected != null), "a picture for each, and a happy one")
	_check(_progress.selected_character.is_empty(), "nothing chosen yet")
	await _test_lineup(select, characters)

	# 3. Back to the title, without choosing.
	await _press(KEY_ESCAPE)
	_check(await _until(func() -> bool: return current_scene is TitleScreen), "Esc goes back to the title")
	_check(_progress.selected_character.is_empty(), "without choosing")

	# 4. Choosing starts a new run with that character in the ball.
	_progress.carried_health = 9
	select = await _open()
	await _press(KEY_RIGHT)
	await _press(KEY_ENTER)
	_check((select.get_node("%Words") as Label).text == characters[1].chosen_line, "who is chosen says so")
	await _press(KEY_ESCAPE)  # too late to go back
	_check(await _until(func() -> bool: return current_scene is CaptureStory), "choosing starts the story")
	await _press(KEY_ESCAPE)
	_check(await _until(func() -> bool: return current_scene is Level), "and then the game")
	var level := current_scene as Level
	_check(level.get_stage_id() == "stage_01" and level.health == level.max_health, "stage 1, full health")
	_check(_progress.selected_character == characters[1].id and _rides_in(level.ball, characters[1]), "with that character in the ball")
	level.start_sequence.skip()
	await _wait(5)
	_check((level.ball.get_node("Character") as BallCharacter).get_current_animation() == BallCharacter.ANIM_IDLE, "and animated")

	# 5. It is preselected the next time.
	select = await _open()
	_check((select.get_node("%Roster").get_child(1) as Button).has_focus(), "the last choice is preselected")
	unload_current_scene()

	# 6. Without a choice (a stage run on its own) the capsule rides along.
	_progress.selected_character = ""
	await _check_fixture("capsule without a choice", func(ball: Ball) -> bool: return ball.has_node("Character/Model/Body") and ball.has_node("Character/AnimationPlayer"))
	_progress.selected_character = "nobody"
	await _check_fixture("and with an unknown one", func(ball: Ball) -> bool: return ball.has_node("Character/Model/Body"))
	_progress.clear()

	await _test_floating()
	await _test_best_run()
	await _test_layout()
	for _i in 10:
		await process_frame  # let sounds finish releasing before quitting
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


## Vertices of skinned meshes without bone weights; they would collapse and pull
## the model out of shape.
func _unweighted_vertices(model: Node) -> int:
	var count: int = 0
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var instance := node as MeshInstance3D
		if instance.skin == null:
			continue
		for surface: int in instance.mesh.get_surface_count():
			var arrays: Array = instance.mesh.surface_get_arrays(surface)
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var vertex_count: int = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			var per_vertex: int = weights.size() / vertex_count
			for vertex: int in vertex_count:
				var total: float = 0.0
				for i: int in per_vertex:
					total += weights[vertex * per_vertex + i]
				if total < 0.01:
					count += 1
	return count


## A floating character rises and never plays the run clip; others run.
func _test_floating() -> void:
	for character: CharacterData in CharacterCatalog.get_all():
		_progress.selected_character = character.id
		var level: Level = Stages.basic()
		root.add_child(level)
		await _wait(3)
		var rider := level.ball.get_node("Character") as BallCharacter
		var clips: Dictionary[StringName, bool] = {}
		var highest: float = 0.0
		for i in 60:
			level.ball.linear_velocity = Vector3(0.0, 0.0, -4.0)
			await physics_frame
			await process_frame
			clips[rider.get_current_animation()] = true
			if i >= 40:  # settled in
				highest = maxf(highest, rider.global_position.y - level.ball.get_global_transform_interpolated().origin.y)
		_check(clips.has(BallCharacter.ANIM_RUN) != character.floats, "%s %s" % [character.id, "doesn't run" if character.floats else "runs"])
		_check(clips.has(BallCharacter.ANIM_FLOAT) == character.floats, "%s float clip" % character.id)
		_check((highest > 0.04) == character.floats, "%s rises %.2f m" % [character.id, highest])
		level.free()
	_progress.clear()


## Shown per character, once it has finished a run.
func _test_best_run() -> void:
	_progress.clear()
	_progress.selected_character = "pip"
	_progress.record_run_time("stage_01", 100.0)
	_progress.finish_run()
	var select: CharacterSelect = await _open()
	_check(not (select.get_node("%BestRun") as Control).visible, "no Time Attack rank in the normal game")
	unload_current_scene()
	_progress.is_time_attack = true
	select = await _open()
	var best_run: Control = select.get_node("%BestRun")
	_check(best_run.visible and (select.get_node("%RunRankLabel") as Label).text == "A"
		and (select.get_node("%RunTimeLabel") as Label).text == "100.00", "Pip's Time Attack rank and time")
	(select.get_node("%Roster").get_child(0) as Button).grab_focus()
	_check(not best_run.visible, "none for Bolt, who hasn't finished a run")
	unload_current_scene()
	_progress.is_time_attack = false
	_progress.clear()


## Everybody is there, whoever is selected in front and in the light, and greets us in front
## of their own colors.
func _test_lineup(select: CharacterSelect, characters: Array[CharacterData]) -> void:
	var lineup: SelectLineup = select.get_node("%Lineup")
	var bubble: SpeechBubble = select.get_node("%Bubble")
	var backdrop: ShaderMaterial = (select.get_node("%Backdrop") as MeshInstance3D).material_override
	_check(lineup._members.size() == characters.size(), "everybody is there")
	for index: int in [0, 1]:
		var character: CharacterData = characters[index]
		(select.get_node("%Roster").get_child(index) as Button).grab_focus()
		_check(await _until(func() -> bool: return bubble.visible), "%s says something" % character.id)
		_check((select.get_node("%Words") as Label).text in character.select_lines, "one of their lines")
		await create_timer(0.5).timeout
		_check(backdrop.get_shader_parameter(&"color") == character.select_color
			and backdrop.get_shader_parameter(&"sign_texture") == character.select_sign, "in front of their colors")
		await create_timer(0.6).timeout
		_check([["Speed", character.speed], ["Brake", character.brake], ["Weight", character.weight], ["Air", character.air]].all(func(stat: Array) -> bool:
			return is_equal_approx((select.get_node("%%%sBar" % stat[0]) as StatBar).filled, stat[1])), "the bars are filled as far as their stats")
		_check((select.get_node("%PowerLabel") as Label).text == character.power_name
			and (select.get_node("%PowerIcon") as TextureRect).texture == character.power_icon and character.power_icon != null, "their ability with its icon")
		for member: SelectLineup.Member in lineup._members:
			var is_front: bool = member.character.data == character
			_check(member.character.global_position.z > 0.0 if is_front else member.character.global_position.z < 0.0,
				"%s is %s" % [member.character.data.id, "in front" if is_front else "behind"])
			_check(is_zero_approx(member.shade) if is_front else is_equal_approx(member.shade, 1.0), "and %s" % ["lit" if is_front else "in the shade"])


func _test_layout() -> void:
	for size: Vector2i in SIZES:
		var viewport := SubViewport.new()
		viewport.size = size
		root.add_child(viewport)
		var select: Node = load(CharacterSelect.SCENE_PATH).instantiate()
		viewport.add_child(select)
		await _wait(3)
		var screen := Rect2(Vector2.ZERO, Vector2(size))
		var outside: Array[Node] = select.find_children("*", "Control", true, false).filter(func(n: Node) -> bool:
			return not screen.encloses((n as Control).get_global_rect()))
		_check(outside.is_empty(), "fits at %s %s" % [size, outside])
		var info: Rect2 = (select.get_node("%InfoPanel") as Control).get_global_rect()
		_check(not info.intersects((select.get_node("%Roster") as Control).get_global_rect()), "the panel doesn't cover the portraits")
		for index: int in CharacterCatalog.get_all().size():
			(select.get_node("%Roster").get_child(index) as Button).grab_focus()
			var character: CharacterData = select._shown
			select._lineup.bring_forward(character, true)
			select._has_greeted = true
			await _wait(2)
			for line: String in character.select_lines + PackedStringArray([character.chosen_line]):
				select._say(line)
				var box: Rect2 = Rect2(select._bubble.position, select._bubble.size)
				_check(screen.encloses(box) and not box.intersects(info)
					and not box.intersects((select.get_node("%TitleLabel") as Control).get_global_rect()), "room for \"%s\"" % line)
		viewport.free()


func _open() -> CharacterSelect:
	change_scene_to_file(CharacterSelect.SCENE_PATH)
	await process_frame
	await _until(func() -> bool: return current_scene is CharacterSelect)
	await process_frame
	return current_scene as CharacterSelect


func _shows(select: CharacterSelect, character: CharacterData) -> bool:
	return (select.get_node("%NameLabel") as Label).text == character.display_name \
			and (select.get_node("%SpeedBar") as StatBar).value == character.speed \
			and (select.get_node("%AirBar") as StatBar).value == character.air \
			and select._lineup.get_front().data == character


func _rides_in(ball: Ball, character: CharacterData) -> bool:
	var rider: Node = ball.get_node("Character")
	return not rider.has_node("Model") and rider.get_children().any(func(n: Node) -> bool:
		return n.scene_file_path == character.model.resource_path)


func _check_fixture(what: String, condition: Callable) -> void:
	var level: Level = Stages.basic()
	root.add_child(level)
	await _wait(3)
	_check(condition.call(level.ball), what)
	level.free()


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


func _wait(frames: int) -> void:
	for _i in frames:
		await process_frame


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
