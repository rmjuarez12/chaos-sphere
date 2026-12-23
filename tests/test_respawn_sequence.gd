extends SceneTree
## Headless check for the respawn transition: after a fall or time over the
## camera travels back smoothly and the ball drops in, in about a second, to the
## start or the checkpoint; and every real respawn point has room above it.
## Run: godot --headless --path . --script res://tests/test_respawn_sequence.gd

const Stages := preload("res://tests/stage_fixtures.gd")
const STAGE_COUNT := 5

var _failures: int = 0
var _level: Level
var _started: int = 0
var _respawns: int = 0


func _initialize() -> void:
	await process_frame  # nothing is in the tree before the first frame
	_level = Stages.gated()
	_level.fall_respawn_delay = 0.2
	_level.time_over_delay = 0.2
	_level.game_over_delay = 0.3
	_level.checkpoint_dialogue = null
	_level.respawn_sequence = RespawnSequence.new()
	_level.add_child(_level.respawn_sequence)
	_level.respawn_started.connect(func() -> void: _started += 1)
	_level.ball_respawned.connect(func() -> void: _respawns += 1)
	root.add_child(_level)
	await _wait_physics(10)
	_check(_respawns == 1 and _level.ball.visible, "no transition when the stage loads")

	await _fall_and_watch("fall", _level.spawn_point.global_position)

	_level.level_timer.reset(0.1)
	_level.level_timer.start()
	await _watch("time over", _level.spawn_point.global_position)

	var checkpoint: Checkpoint = _level.get_node("Checkpoint")
	checkpoint.is_locked = false  # as if the gate before it were open
	_level.ball.reset_to(checkpoint.get_respawn_transform(_level.ball.ball_radius))
	await _level.ball.teleported
	await _wait_physics(5)
	var at: Vector3 = checkpoint.global_position + Vector3.UP * _level.ball.ball_radius
	await _fall_and_watch("checkpoint", at)
	_check((-_level.camera_rig.global_basis.z).dot(Vector3.LEFT) > 0.99, "facing the checkpoint's way")

	_level.health = 1
	await _fall_and_watch("game over", _level.spawn_point.global_position)
	_level.free()

	await _test_room_above()
	for _i in 10:
		await process_frame  # let sounds finish releasing before quitting
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _fall_and_watch(what: String, expected: Vector3) -> void:
	_level.ball.reset_to(Transform3D(Basis.IDENTITY, Vector3(0.0, -14.0, 0.0)))
	await _level.ball.teleported
	await _watch(what, expected)


## Follows one respawn from start to finish, with the stick held all along.
func _watch(what: String, expected: Vector3) -> void:
	var ball: Ball = _level.ball
	var rig: CameraRig = _level.camera_rig
	var message: Label = _level.get_node("Hud").get_node("%MessageLabel")
	var started: int = _started
	var respawns: int = _respawns
	for _i in 200:
		if _started > started:
			break
		await physics_frame
	Input.action_press("tilt_right")
	var distance: float = rig.get_view().origin.distance_to(expected)
	var last_view: Vector3 = rig.get_view().origin
	var biggest_step: float = 0.0
	var message_hidden: bool = true
	var drop_from: float = 0.0
	var ticks: int = 0
	while _respawns == respawns and ticks < 300:
		await physics_frame
		ticks += 1
		biggest_step = maxf(biggest_step, rig.get_view().origin.distance_to(last_view))
		last_view = rig.get_view().origin
		message_hidden = message_hidden and not message.visible
		if ball.visible:
			drop_from = maxf(drop_from, ball.global_position.y - expected.y)
	Input.action_release("tilt_right")
	_check(ticks >= 45 and ticks <= 80, "%s: takes about a second (%.2f s)" % [what, ticks / 60.0])
	_check(biggest_step < maxf(distance * 0.16, 1.0), "%s: camera glides back (%.0f m, biggest step %.1f m)" % [what, distance, biggest_step])
	_check(drop_from > 5.0 and message_hidden, "%s: ball drops in from above, message gone" % what)
	_check(ball.global_position.distance_to(expected) < 0.4 and ball.visible and not ball.freeze and _level.state == Level.State.PLAYING,
		"%s: lands on the respawn point, play starts" % what)


func _test_room_above() -> void:
	for number in range(1, STAGE_COUNT + 1):
		var level: Level = load("res://scenes/levels/stage_%02d.tscn" % number).instantiate()
		root.add_child(level)
		await _wait_physics(3)
		var points: Array[Vector3] = [level.spawn_point.global_position]
		for checkpoint: Checkpoint in level._checkpoints:
			points.append(checkpoint.get_respawn_transform(level.ball.ball_radius).origin)
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = SphereShape3D.new()
		(query.shape as SphereShape3D).radius = level.ball.ball_radius
		query.collision_mask = 2
		var clear: bool = level.respawn_sequence != null
		for point: Vector3 in points:
			query.transform = Transform3D(Basis.IDENTITY, point + Vector3.UP * 0.1)
			query.motion = Vector3.UP * level.respawn_sequence.drop_height
			clear = clear and level.get_world_3d().direct_space_state.cast_motion(query)[0] >= 1.0
		_check(clear, "stage %d: room to drop in at all %d respawn point(s)" % [number, points.size()])
		level.free()


func _wait_physics(frames: int) -> void:
	for _i in frames:
		await physics_frame


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
