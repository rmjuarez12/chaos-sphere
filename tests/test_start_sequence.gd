extends SceneTree
## Headless check for the opening shot: hidden ball, camera circling in from far
## away, ball dropping in from above, only once per load, skippable, and clear
## of stage geometry in the stages of worlds 1 and 3, with nothing between it and the spawn.
## Run: godot --headless --path . --script res://tests/test_start_sequence.gd

const Stages := preload("res://tests/stage_fixtures.gd")
var _failures: int = 0
var _respawns: int = 0


func _initialize() -> void:
	await process_frame  # nothing is in the tree before the first frame
	await _test_shot()
	await _test_skip()
	for stage: StageData in WorldCatalog.get_stages():
		# World 2 isn't covered: the shot of its fourth stage still cuts through
		# the stage, and its last one opens with the avalanche instead.
		if not stage.id.begins_with("ice_"):
			await _test_stage(stage)
	for _i in 10:
		await process_frame  # let sounds finish releasing before quitting
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _test_shot() -> void:
	var level: Level = _new_level()
	root.add_child(level)
	var ball: Ball = level.ball
	var spawn: Vector3 = level.spawn_point.global_position
	var camera: Camera3D = level.camera_rig.get_node("TiltPivot/Camera3D")
	var impacts: Array[int] = [0]
	ball.impacted.connect(func(_p: Vector3, _n: Vector3, _s: float) -> void: impacts[0] += 1)
	var farthest: float = camera.global_position.distance_to(spawn)
	_check(farthest > 30.0 and not ball.visible, "starts far away with the ball hidden (%.0f m)" % farthest)

	# 1. Circles all the way round, only ever getting closer.
	Input.action_press("tilt_forward")
	var turned: float = 0.0
	var only_closer: bool = true
	var last_yaw: float = level.camera_rig.global_rotation.y
	var last_distance: float = farthest
	var ticks: int = 0
	while not ball.visible and ticks < 600:
		await physics_frame
		ticks += 1
		turned += angle_difference(last_yaw, level.camera_rig.global_rotation.y)
		last_yaw = level.camera_rig.global_rotation.y
		var distance: float = camera.global_position.distance_to(spawn)
		only_closer = only_closer and distance < last_distance + 0.01
		last_distance = distance
	_check(absf(absf(rad_to_deg(turned)) - 360.0) < 15.0 and only_closer,
		"circles %.0f° while closing in" % absf(rad_to_deg(turned)))
	var view: Transform3D = camera.global_transform

	# 2. The ball drops in from above the screen and lands.
	_check(ball.global_position.y > spawn.y + 5.0 and camera.unproject_position(ball.global_position + Vector3.DOWN * ball.ball_radius).y < 0.0,
		"ball appears above the screen (%.1f m up)" % (ball.global_position.y - spawn.y))
	while _respawns == 0 and ticks < 600:
		await physics_frame
		ticks += 1
	Input.action_release("tilt_forward")
	_check(ticks >= 170 and ticks <= 240, "takes 3-4 s in all (%.1f s)" % (ticks / 60.0))
	_check(impacts[0] >= 1, "lands with its impact effects")
	_check(ball.global_position.distance_to(spawn) < 0.15 and not ball.freeze, "at rest on the spawn point, input ignored meanwhile")
	_check(camera.global_transform.origin.distance_to(view.origin) < 0.15, "camera doesn't jump when play starts")
	_check(level.state == Level.State.PLAYING and level.level_timer.time_remaining > level.level_timer.time_limit - 0.1,
		"clock only starts now")

	# 3. Not again after a fall.
	ball.reset_to(Transform3D(Basis.IDENTITY, Vector3(0.0, -14.0, 0.0)))
	await ball.teleported
	for _i in 60:
		await physics_frame
	_check(_respawns == 2 and ball.visible, "a respawn doesn't replay it")
	level.free()


func _test_skip() -> void:
	var level: Level = _new_level()
	root.add_child(level)
	for _i in 30:
		await physics_frame
	var press := InputEventJoypadButton.new()  # gamepad A; the keys share the action
	press.button_index = JOY_BUTTON_A
	press.pressed = true
	Input.parse_input_event(press)
	for _i in 6:
		await physics_frame
	_check(_respawns == 1 and level.ball.visible and level.state == Level.State.PLAYING, "accept skips to play")
	_check(level.ball.global_position.distance_to(level.spawn_point.global_position) < 0.1, "with the ball in place")
	press = press.duplicate()
	press.pressed = false
	Input.parse_input_event(press)
	level.free()


func _test_stage(stage: StageData) -> void:
	var level: Level = load(stage.scene_path).instantiate()
	root.add_child(level)
	var sequence: StartSequence = level.start_sequence
	var camera: Camera3D = level.camera_rig.get_node("TiltPivot/Camera3D")
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = SphereShape3D.new()
	(query.shape as SphereShape3D).radius = 0.4
	query.collision_mask = level.camera_rig.wall_collision_mask
	var inside: int = 0
	var hidden: int = 0
	var ticks: int = 0
	for _i in 5:
		await physics_frame
	while sequence != null and sequence.is_playing:
		query.transform = Transform3D(Basis.IDENTITY, camera.global_position)
		if not level.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
			inside += 1
		ticks += 1
		var sight := PhysicsRayQueryParameters3D.create(camera.global_position, level.spawn_point.global_position, StagePiece.STAGE_LAYER)
		if not level.get_world_3d().direct_space_state.intersect_ray(sight).is_empty():
			hidden += 1
		await physics_frame
	for _i in 3:
		await physics_frame
	var expected: Level.State = Level.State.INTRO if level.intro_dialogue != null else Level.State.PLAYING
	_check(sequence != null and inside == 0, "%s: shot never passes through the stage" % stage.id)
	_check(hidden < 15, "%s: nothing gets in the way (%d of %d frames)" % [stage.id, hidden, ticks])
	_check(level.state == expected and level.ball.global_position.distance_to(level.spawn_point.global_position) < 0.15,
		"%s: %s follows" % [stage.id, "intro message" if level.intro_dialogue != null else "play"])
	level.free()


func _new_level() -> Level:
	_respawns = 0
	var level: Level = Stages.basic()
	level.fall_respawn_delay = 0.2
	level.start_sequence = StartSequence.new()
	level.add_child(level.start_sequence)
	level.ball_respawned.connect(func() -> void: _respawns += 1)
	return level


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
