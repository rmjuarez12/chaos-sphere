extends SceneTree
## Headless check for the music: title, stages and ending have their own, it
## carries on from stage to stage without starting over, loops, and gets
## quieter while paused and on a game over. Also the bumper's sound.
## Run: godot --headless --path . --script res://tests/test_music.gd

var _failures: int = 0
var _music: GameMusic
var _player: AudioStreamPlayer


func _initialize() -> void:
	await process_frame  # nothing is in the tree before the first frame
	_music = root.get_node("MusicAudio")
	_player = _music.get_node("Player")
	_music.fade_out_duration = 0.1
	_music.quiet_fade_duration = 0.1

	# 1. Title, character select, then stage 1.
	await _go_to(TitleScreen.SCENE_PATH)
	_check(_player.playing and _player.stream == _music.title_music, "title music")
	await _go_to(CharacterSelect.SCENE_PATH)
	await _wait(20)
	_check(_player.playing and _player.stream == _music.character_select_music and is_equal_approx(_player.volume_db, _music.character_select_volume_db), "character select music")
	await _go_to("res://scenes/levels/stage_01.tscn")
	var world: WorldData = (current_scene as Level).get_world()
	var stage_volume: float = _music.stage_volume_db + world.music_gain_db
	await _wait(20)
	_check(_player.playing and _player.stream == world.music and is_equal_approx(_player.volume_db, stage_volume), "the world's own stage music")

	# 2. The next stage: not restarted, not even briefly stopped.
	var playback: AudioStreamPlayback = _player.get_stream_playback()
	await _go_to("res://scenes/levels/stage_02.tscn")
	await _wait(20)
	_check(_player.playing and _player.get_stream_playback() == playback, "carries on into the next stage")

	# 3. Quieter while paused.
	var level := current_scene as Level
	level.intro_dialogue = null
	level.start_sequence.skip()
	await _until(func() -> bool: return level.state == Level.State.PLAYING)
	var menu: PauseMenu = level.get_node("PauseMenu")
	menu.open()
	await _wait(20)
	var quiet: float = stage_volume + _music.quiet_db
	_check(paused and _player.playing and is_equal_approx(_player.volume_db, quiet), "quieter while paused (%.1f)" % _player.volume_db)
	menu.close()
	await _wait(20)
	_check(is_equal_approx(_player.volume_db, stage_volume), "and back")

	# 4. Quieter on a game over, back with the retry.
	level.health = 1
	level.fall_respawn_delay = 0.1
	level._on_ball_fell(level.ball)
	await _until(func() -> bool: return level.game_over_menu._accepts_input)
	_check(is_equal_approx(_player.volume_db, quiet), "quieter on a game over")
	level.game_over_menu._choose(GameOverMenu.Choice.RETRY_STAGE)
	await _wait(20)
	_check(is_equal_approx(_player.volume_db, stage_volume) and _player.get_stream_playback() == playback, "back with a retry, still the same run")

	# 5. Back to title from the pause menu isn't left quiet.
	await _until(func() -> bool: return level.state == Level.State.PLAYING)
	menu.open()
	menu._on_title_pressed()
	await _until(func() -> bool: return current_scene is TitleScreen)
	await _wait(20)
	_check(_player.stream == _music.title_music and is_equal_approx(_player.volume_db, _music.title_volume_db), "title music again, at full level")

	# 6. Ending: after its fanfare.
	await _go_to("res://scenes/ui/ending_screen.tscn")
	await _wait(20)
	_check(not _player.playing, "silent during the fanfare")
	(current_scene.get_node("FanfarePlayer") as AudioStreamPlayer).finished.emit()
	_check(_player.playing and _player.stream == _music.ending_music, "then the ending music")
	unload_current_scene()

	# 7. The danger music, for bosses, and the chase music.
	_music._switch_to(GameMusic.Track.DANGER)
	await _wait(20)
	_check(_player.playing and _player.stream == _music.danger_music and is_equal_approx(_player.volume_db, _music.danger_volume_db), "danger music")
	_music._switch_to(GameMusic.Track.CHASE)
	await _wait(20)
	_check(_player.playing and _player.stream == _music.chase_music and is_equal_approx(_player.volume_db, _music.chase_volume_db), "chase music")

	# 8. Every world and the Warden have their own, at their own volume.
	var streams: Array[AudioStream] = [_music.title_music, _music.character_select_music, _music.stage_music, _music.danger_music, _music.chase_music, _music.ending_music]
	for each: WorldData in WorldCatalog.get_all():
		_music._switch_to(GameMusic.Track.STAGE, each.music, each.music_gain_db)
		await _wait(20)
		_check(each.music != null and each.music not in streams and _player.stream == each.music and is_equal_approx(_player.volume_db, _music.stage_volume_db + each.music_gain_db), "%s has its own" % each.id)
		streams.append(each.music)
	var warden: Warden = load("res://scenes/bosses/warden.tscn").instantiate()
	_music._switch_to(GameMusic.Track.DANGER, warden.music, warden.music_gain_db)
	await _wait(20)
	_check(warden.music != null and warden.music not in streams and _player.stream == warden.music and is_equal_approx(_player.volume_db, _music.danger_volume_db + warden.music_gain_db), "so does the Warden")
	streams.append(warden.music)
	warden.free()

	# 9. All of them loop over their whole length.
	for stream: AudioStream in streams:
		_music._make_loop(stream)
		var loops: bool = stream.get("loop") == true
		if stream is AudioStreamWAV:
			var wav := stream as AudioStreamWAV
			loops = wav.loop_mode == AudioStreamWAV.LOOP_FORWARD and absf(float(wav.loop_end) / wav.mix_rate - wav.get_length()) < 0.05
		_check(loops, "%s loops (%.1f s)" % [stream.resource_path.get_file(), stream.get_length()])
	_music._switch_to(GameMusic.Track.NONE)
	await _wait(20)

	# 10. Bumper.
	var bumper: Bumper = load("res://scenes/stage_parts/bumper.tscn").instantiate()
	var ball: Ball = load("res://scenes/ball/ball.tscn").instantiate()
	ball.position = Vector3(1.3, 0.75, 0.0)
	root.add_child(bumper)
	root.add_child(ball)
	await _wait(10)
	var sound: AudioStreamPlayer3D = bumper.get_node("BumpSound")
	_check(sound.stream == bumper.bump_sound and bumper.bump_sound != null, "bumper sound on a kick")
	bumper.free()
	ball.free()

	# 11. No stage has silent bumpers. (The editor can save "no sound" into a stage
	# that is open while a new sound is added to the bumper's script.)
	for stage: StageData in WorldCatalog.get_stages():
		var scene: Node = load(stage.scene_path).instantiate()
		var bumpers: Array[Node] = scene.find_children("*", "StaticBody3D", true, false).filter(func(n: Node) -> bool: return n is Bumper)
		_check(bumpers.all(func(n: Node) -> bool: return (n as Bumper).bump_sound != null), "%s: %d bumpers, all with sound" % [stage.id, bumpers.size()])
		scene.free()

	for _i in 10:
		await process_frame  # let sounds finish releasing before quitting
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _go_to(path: String) -> void:
	change_scene_to_file(path)
	await _until(func() -> bool: return current_scene != null and current_scene.scene_file_path == path)


func _until(condition: Callable) -> void:
	# Real time, not frames: stages load in the background.
	var give_up_at: int = Time.get_ticks_msec() + 10000
	while Time.get_ticks_msec() < give_up_at:
		if condition.call() and not (root.get_node("Transition") as ScreenTransition).is_playing:
			return
		await physics_frame


func _wait(frames: int) -> void:
	for _i in frames:
		await physics_frame


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
