extends SceneTree
## Headless check for the characters' voices: every character has its sounds,
## and the right one plays when hit, on hard impacts and on falling off.
## Run: godot --headless --path . --script res://tests/test_character_voice.gd

const Stages := preload("res://tests/stage_fixtures.gd")

var _failures: int = 0
var _level: Level
var _voice: CharacterVoice


func _initialize() -> void:
	await process_frame  # nothing is in the tree before the first frame
	var progress: PlayerProgress = root.get_node("GameProgress")

	# 1. The files.
	for character: CharacterData in CharacterCatalog.get_all():
		_check(character.hit_sounds.size() == 3 and not character.hit_sounds.has(null), "%s: 3 hit sounds" % character.id)
		_check(character.impact_sounds.size() == 2 and not character.impact_sounds.has(null), "%s: 2 impact sounds" % character.id)
		_check(character.lost_control_sounds.size() == 2 and not character.lost_control_sounds.has(null), "%s: 2 lost control sounds" % character.id)
		for sound: String in ["fall_sound", "goal_sound", "checkpoint_sound", "shard_sound", "game_over_sound"]:
			_check(character.get(sound) != null, "%s: %s" % [character.id, sound])

	for character: CharacterData in CharacterCatalog.get_all():
		progress.selected_character = character.id
		await _start_level()
		var ball: Ball = _level.ball

		# 2. Hits: never the same sound twice in a row, and not too quickly.
		var used: Dictionary[AudioStream, bool] = {}
		var repeats: int = 0
		var last: AudioStream = null
		for _i in 20:
			_voice._time_since_line = INF
			ball.take_hit()
			repeats += int(_voice.stream == last)
			last = _voice.stream
			used[last] = true
		_check(used.size() == 3 and repeats == 0 and used.keys().all(func(s: AudioStream) -> bool: return character.hit_sounds.has(s)), "%s: varies between its hit sounds" % character.id)
		ball.take_hit()
		_check(_voice.stream == last, "a second hit right away stays silent")

		# 3. Impacts.
		_quiet()
		ball.impacted.emit(Vector3.ZERO, Vector3.UP, _voice.impact_min_strength - 1.0)
		_check(_voice.stream == last, "soft impacts stay silent")
		ball.impacted.emit(Vector3.ZERO, Vector3.UP, _voice.impact_min_strength + 1.0)
		_check(character.impact_sounds.has(_voice.stream), "a hard one has its own sound")
		ball.take_hit()
		_check(character.hit_sounds.has(_voice.stream), "a hit cuts it off")
		ball.impacted.emit(Vector3.ZERO, Vector3.UP, 20.0)
		_check(character.hit_sounds.has(_voice.stream), "but not the other way round")

		# The other moments.
		_quiet()
		_voice.ball_character.lost_control.emit()
		_check(character.lost_control_sounds.has(_voice.stream), "losing control")
		_quiet()
		_voice.stream = null
		_voice.ball_character.lost_control.emit()
		_check(_voice.stream == null, "but not again right away")
		_level.checkpoint_reached.emit(0)
		_check(_voice.stream == character.checkpoint_sound, "a checkpoint")
		_voice._time_since_line = INF
		ball.take_hit()
		_check(_voice.stream == character.checkpoint_sound, "a grunt doesn't cut it off")
		_level.shard_changed.emit(false, false)
		_check(_voice.stream == character.checkpoint_sound, "silent when the shard is put back")
		_level.shard_changed.emit(true, false)
		_check(_voice.stream == character.shard_sound, "picking up the shard")
		_quiet()
		paused = true
		_level.checkpoint_reached.emit(0)
		await process_frame
		_check(_voice.playing and _voice.can_process(), "keeps talking while a message pauses the game")
		paused = false

		# 4. Falling off cuts off anything; nothing else is said until play goes on.
		_level._on_ball_fell(ball)
		_check(_voice.stream == character.fall_sound and _voice.playing, "falling off")
		_voice._time_since_line = INF
		ball.take_hit()
		ball.impacted.emit(Vector3.ZERO, Vector3.UP, 20.0)
		_check(_voice.stream == character.fall_sound, "silent while respawning")
		_level._end_game()
		_check(_voice.stream == character.game_over_sound, "game over")
		_level.free()

		# Clearing a stage with the shard in hand says the goal line only.
		await _start_level()
		_level.shard_held = true
		_level._on_goal_reached(_level.ball)
		_check(_voice.stream == character.goal_sound, "reaching the goal")
		_level.free()

	# 5. For real: a drop, a bumper and a sweeper.
	await _start_level()
	var bumper: Bumper = load("res://scenes/stage_parts/bumper.tscn").instantiate()
	bumper.position = Vector3(0.0, 0.0, 10.0)
	_level.add_child(bumper)
	_level.ball.reset_to(Transform3D(Basis.IDENTITY, Vector3(0.0, 4.0, 14.0)))
	_check(await _until_line(CharacterVoice.Line.IMPACT), "landing from 3 m up")
	_quiet()
	_level.ball.linear_velocity = Vector3(0.0, 0.0, -8.0)
	_check(await _until_line(CharacterVoice.Line.HIT), "rolling into a bumper")
	bumper.free()
	_level.ball.reset_to(Transform3D(Basis.IDENTITY, Vector3(5.0, 0.8, 12.0)))
	await _level.ball.teleported
	_quiet()
	_voice.last_line = CharacterVoice.Line.NONE
	var sweeper: Node3D = load("res://scenes/platforms/sweeper.tscn").instantiate()
	sweeper.position = Vector3(0.0, 0.0, 14.0)
	_level.add_child(sweeper)
	_check(await _until_line(CharacterVoice.Line.HIT), "caught by a sweeper")
	sweeper.free()
	_level.ball.reset_to(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.76, 17.0)))
	await _level.ball.teleported
	_quiet()
	_level.ball.linear_velocity = Vector3(0.0, 0.0, -15.0)
	_check(await _until_line(CharacterVoice.Line.LOST_CONTROL), "rolling too fast")
	_level.free()

	# 6. Without a chosen character (a stage run on its own) nobody speaks.
	progress.clear()
	await _start_level()
	_level.ball.take_hit()
	_level._on_ball_fell(_level.ball)
	_check(_voice.stream == null, "the capsule is silent")
	_level.free()

	for _i in 10:
		await process_frame  # let sounds finish releasing before quitting
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _start_level() -> void:
	_level = Stages.basic()
	root.add_child(_level)
	_voice = _level.ball.get_node("Voice")
	for _i in 100:
		if _level.state == Level.State.PLAYING:
			break
		await physics_frame


## As if the last line ended a while ago.
func _quiet() -> void:
	_voice.stop()
	_voice._time_since_line = INF


func _until_line(line: CharacterVoice.Line) -> bool:
	for _i in 300:
		if _voice.last_line == line and _voice._time_since_line < 0.1:
			return true
		await physics_frame
	return false


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
