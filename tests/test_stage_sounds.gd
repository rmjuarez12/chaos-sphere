extends SceneTree
## Headless check for the stage sounds: the 10-second warning plays once as the
## clock gets there, the last 5 seconds are counted down, and time over, game
## over and goal play theirs.
## Run: godot --headless --path . --script res://tests/test_stage_sounds.gd

const Stages := preload("res://tests/stage_fixtures.gd")
const STAGE_SOUNDS := preload("res://scenes/systems/stage_sounds.tscn")

var _failures: int = 0
var _level: Level
var _sounds: StageSounds
var _player: AudioStreamPlayer


func _initialize() -> void:
	await process_frame  # nothing is in the tree before the first frame
	_level = Stages.basic()
	_level.time_over_delay = 0.2
	_sounds = STAGE_SOUNDS.instantiate()
	_sounds.level = _level
	_sounds.level_timer = _level.level_timer
	_level.add_child(_sounds)
	root.add_child(_level)
	_player = _sounds.get_node("Player")
	var timer: LevelTimer = _level.level_timer
	await _until_playing()
	_check(not _player.playing and _player.stream == null, "silent at the start")

	timer.time_remaining = 10.1
	await _wait_physics(3)
	_check(_player.stream == null, "nothing before 10 s")
	await _wait_physics(8)
	_check(_player.playing and _player.stream == _sounds.time_warning_sound, "warning at 10 s (%.2f)" % timer.time_remaining)
	_player.stop()
	await _wait_physics(60)
	_check(not _player.playing, "only once")

	# Countdown: one tick per number, from 5 to 1, each with its own sound.
	timer.time_remaining = 5.1
	_player.stream = null
	var ticks: Array[float] = []
	var played: Array[AudioStream] = []
	for _i in 303:
		await physics_frame
		if _player.stream != null:
			ticks.append(timer.time_remaining)
			played.append(_player.stream)
			_player.stop()
			_player.stream = null
	_check(ticks.size() == 5 and range(5).all(func(i: int) -> bool: return absf(ticks[i] - (5 - i)) < 0.06), "a tick at 5, 4, 3, 2 and 1 %s" % [ticks])
	var files: Array = played.map(func(s: AudioStream) -> String: return s.resource_path.get_file())
	_check(files == ["countdown_5.wav", "countdown_4.wav", "countdown_3.wav", "countdown_2.wav", "countdown_1.wav"], "each with its own file %s" % [files])
	await _wait_physics(6)
	_check(_player.playing and _player.stream == _sounds.time_over_sound, "time over at 0")
	await _level.respawn_started
	_check(_player.playing, "and isn't cut off by the respawn")
	_player.stop()
	_player.stream = null
	await _until_playing()

	# A clock refilled below 10 s (stopped) isn't a warning.
	timer.stop()
	timer.reset(5.0)
	_check(_player.stream == null, "no warning when the clock is refilled")
	timer.reset(3.0)
	_check(_player.stream == null, "nor a tick")
	timer.reset()
	timer.start()

	_level.health = 1
	_level.game_over_delay = 0.2
	_level._on_ball_fell(_level.ball)
	for _i in 120:
		if _level.state == Level.State.GAME_OVER:
			break
		await physics_frame
	_check(_player.playing and _player.stream == _sounds.game_over_sound, "game over")
	await _until_playing()
	_check(not _player.playing, "cut off by the restart")

	_level._on_goal_reached(_level.ball)
	_check(_player.playing and _player.stream == _sounds.goal_sound, "goal")
	_level.free()

	for number in range(1, 6):
		var level: Level = load("res://scenes/levels/stage_%02d.tscn" % number).instantiate()
		var sounds := level.get_node_or_null("StageSounds") as StageSounds
		_check(sounds != null and sounds.level == level and sounds.level_timer == level.level_timer
			and is_equal_approx(level.level_timer.warning_threshold, 10.0), "stage %d has them" % number)
		level.free()
	for _i in 10:
		await process_frame  # let sounds finish releasing before quitting
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _until_playing() -> void:
	await physics_frame
	for _i in 300:
		if _level.state == Level.State.PLAYING:
			return
		await physics_frame


func _wait_physics(frames: int) -> void:
	for _i in frames:
		await physics_frame


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
