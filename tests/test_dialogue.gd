extends SceneTree
## Headless check for who says what: the portrait and the name in the DialogueBox follow
## the page, the chosen character and the names in the text; and every speaker in every
## stage and story scene exists, and looks the way they feel.
## Run: godot --headless --path . --script res://tests/test_dialogue.gd

var _failures: int = 0


func _initialize() -> void:
	await process_frame
	var progress: PlayerProgress = root.get_node("GameProgress")
	progress.clear()

	print("  -- who")
	for chosen: String in ["bolt", "pip"]:
		progress.selected_character = chosen
		var other: String = "Pip" if chosen == "bolt" else "Bolt"
		_check(SpeakerData.find("player", root).display_name == chosen.capitalize() and SpeakerData.find("partner", root).display_name == other, "%s, with %s" % [chosen, other])
	_check(SpeakerData.find("bolt", root).portrait != null and SpeakerData.find("warden", root).display_name == "The Warden", "by id, bosses too")
	_check(SpeakerData.find("nobody", root) == null, "nobody else")
	progress.selected_character = ""
	_check(SpeakerData.find("player", root) != null and SpeakerData.find("partner", root).display_name != SpeakerData.find("player", root).display_name, "even before there's a choice")

	print("  -- the box")
	progress.selected_character = "pip"
	var box: DialogueBox = load("res://scenes/ui/dialogue_box.tscn").instantiate()
	box.title = "Title"
	box.pages = PackedStringArray(["{player} and {partner}", "The Warden", "Nobody"])
	box.speakers = PackedStringArray(["player", "warden"])
	box.expressions = PackedStringArray(["joy"])
	var shown: Array = []
	box.page_shown.connect(func(speaker: SpeakerData, face: CharacterModel.Face) -> void: shown.append([speaker, face]))
	root.add_child(box)
	box.open()
	await _until(func() -> bool: return not box._button.disabled)
	_check(box._speaker_box.visible and box._name_label.text == "Pip" and (box._portrait.texture as AtlasTexture).atlas == CharacterCatalog.find("pip").expressions, "the chosen character")
	_check((shown[0][0] as SpeakerData).character_id == "pip" and shown[0][1] == CharacterModel.Face.JOY, "who is happy")
	_check(not box._title_label.visible, "has no title")
	_check(box._body_label.text == "Pip and Bolt", "names in the text")
	_check(box.is_typing() and box._body_label.visible_characters < 3, "which begins with the first letter")
	var looks: Dictionary[Rect2, bool] = {}
	var lengths: Array[int] = []
	var voices: Dictionary[AudioStream, bool] = {}
	for _step: int in 60:
		box._voice._process(0.02)
		lengths.append(box._body_label.visible_characters)
		if box._voice.stream != null:
			voices[box._voice.stream] = true
		looks[(box._portrait.texture as AtlasTexture).region] = true
	_check(looks.size() == 2, "whose mouth moves")
	_check(not box._voice.is_processing() and (box._portrait.texture as AtlasTexture).region == Rect2(768.0, 0.0, 256.0, 256.0), "and comes to rest in a smile")
	_check(lengths[5] < lengths[10] and lengths[-1] == -1, "letter by letter, to the end")
	_check(voices.size() >= 2 and voices.keys().all(func(sound: AudioStream) -> bool: return sound in CharacterCatalog.find("pip").talk_sounds), "with her own voice")
	box._on_button_pressed()
	_check(box.is_typing(), "the next page begins")
	box._on_button_pressed()
	_check(not box.is_typing() and box._body_label.visible_characters == -1 and box._name_label.text == "The Warden", "the button shows the rest of it first")
	_check(box._name_label.text == "The Warden" and box._portrait.texture != null, "then the Warden")
	box._on_button_pressed()
	_check(not box._speaker_box.visible and box._title_label.visible, "then nobody in particular, with the title")
	box.free()

	print("  -- all of them")
	var paths: Array[String] = ["res://scenes/story/capture_story.tscn", "res://scenes/story/escape_story.tscn"]
	for stage: StageData in WorldCatalog.get_stages():
		paths.append(stage.scene_path)
	var spoken: int = 0
	for path: String in paths:
		var scene: Node = load(path).instantiate()
		for node: Node in scene.find_children("*", "DialogueBox", true, false):
			var words := node as DialogueBox
			# The game itself isn't one of us, and what it explains has a title.
			var us := RegEx.create_from_string("(?i)\\b(we|us|our|we're|we'll)\\b")
			var is_right: bool = true
			var has_system: bool = false
			for page: int in words.pages.size():
				if page >= words.speakers.size() or words.speakers[page].is_empty():
					has_system = true
					is_right = is_right and us.search(words.pages[page]) == null
			is_right = is_right and has_system != words.title.is_empty()
			if not is_right:
				_check(false, "%s: %s, who says what" % [path.get_file(), words.name])
			if words.speakers.is_empty():
				continue
			spoken += 1
			is_right = words.speakers.size() == words.pages.size() and words.expressions.size() in [0, words.pages.size()]
			for id: String in words.speakers:
				var speaker: SpeakerData = SpeakerData.find(id, root)
				is_right = is_right and (id.is_empty() or (speaker != null and speaker.portrait != null and speaker.talk_sounds.size() == 5 and not speaker.display_name.is_empty()))
			for page: int in words.speakers.size():
				var mood: String = words.expressions[page] if page < words.expressions.size() else ""
				# Those with a face show what they feel; nobody else can.
				var has_face: bool = words.speakers[page] in ["player", "partner", "bolt", "pip"]
				is_right = is_right and has_face != mood.is_empty() and (mood.is_empty() or CharacterModel.Face.has(mood.to_upper()))
			if not is_right:
				_check(false, "%s: %s" % [path.get_file(), words.name])
		scene.free()
	for world: WorldData in WorldCatalog.get_playable():
		var first: Node = load(world.stages[0].scene_path).instantiate()
		var words: DialogueBox = (first as Level).get_node("IntroDialogue")
		_check(words.speakers.size() > 2 and words.speakers[0] == "partner" and words.speakers.has("player") and words.speakers[-1].is_empty(), "world %d opens with the two of them, then explains" % world.number)
		first.free()
	_check(spoken > 20, "%d dialogues, somebody there for each page" % spoken)

	for _i in 10:
		await process_frame
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _until(condition: Callable) -> bool:
	var give_up_at: int = Time.get_ticks_msec() + 10000
	while Time.get_ticks_msec() < give_up_at:
		if condition.call():
			return true
		await process_frame
	return false


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
