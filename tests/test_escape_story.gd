extends SceneTree
## Headless check for the end of the story: the last stage of World 5 leads to it (but not
## in Time Attack), it plays through its scenes and words by itself, can be skipped, looks
## the same either way, and leads to the ending screen.
## Run: godot --headless --path . --script res://tests/test_escape_story.gd

const STORY_PATH := "res://scenes/story/escape_story.tscn"

var _failures: int = 0
var _progress: PlayerProgress


func _initialize() -> void:
	await process_frame
	_progress = root.get_node("GameProgress")
	_progress.clear()
	_progress.selected_character = "pip"
	_progress.current_world = "world_5"
	await _test_way_in()

	print("  -- played through")
	change_scene_to_file(STORY_PATH)
	await _until(func() -> bool: return current_scene is EscapeStory)
	var story := current_scene as EscapeStory
	_check(story.characters.size() == 2 and story.characters[0].data.id == "pip", "the chosen character first, and the other one")
	_check(story._inside.visible and not story._outside.visible and story.characters[0].visible and not story.characters[1].visible, "it starts inside, with the chosen one alone")
	await _until(func() -> bool: return story._last_time > story.SHATTER - 0.5)
	_check(story._outside.visible and story._world.environment == story.morning and story._chaos_ball._whole.visible, "then the Chaos Ball from the outside")
	await _until(func() -> bool: return story._last_time > story.SHATTER + 0.3)
	_check(not story._chaos_ball._whole.visible and story._chaos_ball._shards.visible, "which breaks to pieces")
	await _until(func() -> bool: return story._free_words.is_open)
	_check(_are_free(story), "both stand on the grass, out of their balls")
	var played: Array[Vector3] = _get_places(story)
	await _read(story._free_words)
	await _until(func() -> bool: return story._warden_words.is_open)
	_check(story._marble.visible and story._marble.position.is_equal_approx(story.MARBLE_PLACE), "the Warden lies next to them")
	await _read(story._warden_words)
	await _until(func() -> bool: return story._last_time > story.SIGN + 1.0)
	_check(story._the_end.modulate.a > 0.99, "The End")
	_check(await _until(func() -> bool: return current_scene is EndingScreen), "and on to the ending screen")
	unload_current_scene()
	await process_frame

	print("  -- skipped")
	change_scene_to_file(STORY_PATH)
	await _until(func() -> bool: return current_scene is EscapeStory)
	story = current_scene as EscapeStory
	for _i in 20:
		await process_frame
	await _press(KEY_ENTER)
	_check(await _until(func() -> bool: return story._free_words.is_open) and _are_free(story) and story._flash.color.a == 0.0, "straight to the first words")
	var skipped: Array[Vector3] = _get_places(story)
	_check(range(2).all(func(i: int) -> bool: return skipped[i].is_equal_approx(played[i])), "where they would have been")
	await _read(story._free_words)
	await _until(func() -> bool: return story.is_playing)
	await _press(KEY_ENTER)
	_check(await _until(func() -> bool: return story._warden_words.is_open), "the second words")
	await _read(story._warden_words)
	await _until(func() -> bool: return story.is_playing)
	await _press(KEY_ENTER)
	_check(await _until(func() -> bool: return current_scene is EndingScreen), "the ending screen")

	for _i in 10:
		await process_frame
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _test_way_in() -> void:
	print("  -- the way in")
	for world: WorldData in WorldCatalog.get_playable():
		var last: Level = load(world.stages[-1].scene_path).instantiate()
		root.add_child(last)
		_check(last._get_ending_path() == (STORY_PATH if world.number == 5 else EndingScreen.SCENE_PATH), "World %d" % world.number)
		_progress.is_time_attack = true
		_check(last._get_ending_path() == TimeAttackEnding.RUN_SCENE_PATH, "not in Time Attack")
		_progress.is_time_attack = false
		for _i in 3:
			await process_frame  # let it finish setting itself up
		last.free()
	_progress.current_world = "world_5"


func _are_free(story: EscapeStory) -> bool:
	return range(story.characters.size()).all(func(i: int) -> bool:
		var one: StoryCharacter = story.characters[i]
		return one.visible and not one._shell.visible and is_equal_approx(one.position.y, one.foot_height))


func _get_places(story: EscapeStory) -> Array[Vector3]:
	var found: Array[Vector3] = []
	for one: StoryCharacter in story.characters:
		found.append(one.position)
	return found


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
		await process_frame


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
