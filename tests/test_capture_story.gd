extends SceneTree
## Headless check for the beginning of the story: it comes before the first stage of World 1
## (but not in Time Attack, and before no other stage), plays through by itself, can be
## skipped, leaves the ending's colors alone, and leads to the stage.
## Run: godot --headless --path . --script res://tests/test_capture_story.gd

const STORY_PATH := "res://scenes/story/capture_story.tscn"
const FIRST_STAGE := "res://scenes/levels/stage_01.tscn"

var _failures: int = 0
var _progress: PlayerProgress


func _initialize() -> void:
	await process_frame
	_progress = root.get_node("GameProgress")
	_progress.clear()
	_progress.selected_character = "pip"
	await _test_way_in()

	print("  -- played through")
	var sky: ShaderMaterial = (load("res://resources/skies/freedom.tres") as Environment).sky.sky_material
	var color: Color = sky.get_shader_parameter(&"top_color")
	change_scene_to_file(STORY_PATH)
	await _until(func() -> bool: return current_scene is CaptureStory)
	var story := current_scene as CaptureStory
	_check(story.characters.size() == 2 and story.characters[0].data.id == "pip", "the chosen character first, and the other one")
	await _until(func() -> bool: return story._finding_words.is_open)
	_check(range(2).all(func(i: int) -> bool: return (story.characters[i].position * Vector3(1.0, 0.0, 1.0)).distance_to(story.places[i]) < 0.35 and not story.characters[i]._shell.visible), "both stand next to the ball, without one of their own")
	_check(not story._chaos_ball._eyes.visible and story._chaos_ball.scale.x < 0.1, "which is small, its eyes shut")
	_check(story._finding_words._name_label.text == "Bolt" and story._finding_words._body_label.text.begins_with("Hey Pip"), "Bolt asks Pip about it")
	await _read(story._finding_words)
	await _until(func() -> bool: return story._voice_words.is_open)
	_check(story._chaos_ball._eyes.visible and story._voice_words._name_label.text == "???" and story._voice_words._portrait.texture != null, "it opens its eyes, and talks")
	await _read(story._voice_words)
	await _until(func() -> bool: return story._last_time > story.FULL)
	_check(story._chaos_ball._eyes.visible and story._chaos_ball.scale.x > 0.9 and story._leaves.visible, "it's huge, and looks at them, in a storm of leaves")
	await _until(func() -> bool: return story._last_time > story.LIFT_OFF + story.LATER + 0.6)
	_check(story.characters.all(func(one: StoryCharacter) -> bool: return one.position.y > one.foot_height + 0.3), "both are off the ground")
	await _until(func() -> bool: return story._last_time > story.SNAP + 0.3)
	_check(story._tunnel.visible and not story._outside.visible and story.characters.all(func(one: StoryCharacter) -> bool: return one._shell.visible), "and in balls, on the way in")
	_check(sky.get_shader_parameter(&"top_color") == color, "the ending's sky is as it was")
	_check(await _until(func() -> bool: return current_scene is Level) and (current_scene as Level).get_stage_id() == "stage_01", "then Stage 1")
	unload_current_scene()
	await process_frame

	print("  -- never below the ground")
	story = load(STORY_PATH).instantiate()
	root.add_child(story)
	await process_frame
	story._tween.kill()
	var lowest: float = 1.0
	for step: int in roundi(story.TUNNEL * 30.0):
		story._show_capture(step / 30.0)
		for one: StoryCharacter in story.characters:
			lowest = minf(lowest, one.position.y - one.foot_height)
	_check(lowest > -0.01, "the lowest: %.2f m" % lowest)
	story.free()

	print("  -- skipped")
	change_scene_to_file(STORY_PATH)
	await _until(func() -> bool: return current_scene is CaptureStory)
	for _i in 20:
		await process_frame
	await _press(KEY_ENTER)
	_check(await _until(func() -> bool: return (current_scene as CaptureStory)._finding_words.is_open), "accept: on to the words")
	await _press(KEY_ESCAPE)
	await process_frame
	_check((root.get_node("Transition") as ScreenTransition).is_playing, "cancel: out of there, even in the middle of them")
	_check(await _until(func() -> bool: return current_scene is Level), "to the stage")

	for _i in 10:
		await process_frame
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _test_way_in() -> void:
	print("  -- the way in")
	for world: WorldData in WorldCatalog.get_playable():
		for stage: StageData in world.stages:
			var is_first: bool = world.number == 1 and stage == world.stages[0]
			if world.get_way_to(stage, false) != (STORY_PATH if is_first else stage.scene_path) or world.get_way_to(stage, true) != stage.scene_path:
				_check(false, stage.id)
	_check(WorldCatalog.get_playable()[0].stages[0].scene_path == FIRST_STAGE, "only before the first stage, and not in Time Attack")
	change_scene_to_file(CharacterSelect.SCENE_PATH)
	await _until(func() -> bool: return current_scene is CharacterSelect)
	(current_scene as CharacterSelect)._choose(CharacterCatalog.get_all()[1])
	_check(await _until(func() -> bool: return current_scene is CaptureStory), "from the character select, in a new game")
	_progress.record_time("stage_01", 20.0)
	for number: int in 2:
		change_scene_to_file(StageSelect.SCENE_PATH)
		await _until(func() -> bool: return current_scene is StageSelect)
		(current_scene as StageSelect)._choose(WorldCatalog.get_playable()[0].stages[number])
		_check(await _until(func() -> bool: return current_scene is CaptureStory if number == 0 else current_scene is Level), "from the stage select, %s" % ["before Stage 1", "not before Stage 2"][number])
	unload_current_scene()
	_progress.selected_character = "pip"
	await process_frame


func _read(words: DialogueBox) -> void:
	for page in words.pages.size():
		await _until(func() -> bool: return not words._button.disabled)
		words.finish_typing()
		await _press(KEY_ENTER)


func _until(condition: Callable) -> bool:
	var give_up_at: int = Time.get_ticks_msec() + 30000
	while Time.get_ticks_msec() < give_up_at:
		if condition.call() and not (root.get_node("Transition") as ScreenTransition).is_playing:
			return true
		await process_frame
	return false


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
