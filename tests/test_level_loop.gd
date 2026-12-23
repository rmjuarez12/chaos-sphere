extends SceneTree
## Headless check for step 3 (spawn, fall-out respawn, goal and restart).
## Run: godot --headless --path . --script res://tests/test_level_loop.gd

const Stages := preload("res://tests/stage_fixtures.gd")
## Read from the stage's SpawnPoint, so the test follows the marker.
var SPAWN: Vector3

var _failures: int = 0
var _fell_count: int = 0
var _goal_count: int = 0
var _respawn_count: int = 0


func _initialize() -> void:
	var level: Node = Stages.basic()
	level.fall_respawn_delay = 0.2
	level.ball_fell_out.connect(func() -> void: _fell_count += 1)
	level.level_completed.connect(func() -> void: _goal_count += 1)
	level.ball_respawned.connect(func() -> void: _respawn_count += 1)
	root.add_child(level)
	var ball: Ball = level.get_node("Ball")
	var rig: CameraRig = level.get_node("CameraRig")
	SPAWN = (level.get_node("SpawnPoint") as Node3D).position

	# 1. The stage starts with the ball at the spawn point.
	await _wait_physics(10)
	_check(_respawn_count == 1, "ball spawned on start (%d spawn(s))" % _respawn_count)
	_check(ball.global_position.distance_to(SPAWN) < 0.1, "ball starts at spawn point")

	# 2. Rolling off the edge is detected, then the ball respawns at the start.
	Input.action_press("tilt_left")
	var fell: bool = await _wait_until(func() -> bool: return _fell_count > 0, 600)
	Input.action_release("tilt_left")
	_check(fell, "falling off the stage is detected")
	var respawned: bool = await _wait_until(func() -> bool: return _respawn_count == 2, 120)
	await _wait_physics(2)
	_check(respawned, "ball respawns after falling")
	_check(ball.global_position.distance_to(SPAWN) < 0.1,
		"respawn puts ball back at spawn (pos %s)" % ball.global_position)
	_check(ball.linear_velocity.length() < 0.5, "respawn clears momentum")
	_check(rig.global_position.distance_to(SPAWN) < 0.5, "camera snaps back to the ball")
	_check(absf(rig.global_rotation.y) < 0.01, "camera faces the spawn heading")

	# 3. Rolling through the goal completes the level, then the stage restarts.
	ball.reset_to(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, -16.0)))
	await _wait_physics(5)
	Input.action_press("tilt_forward")
	var scored: bool = await _wait_until(func() -> bool: return _goal_count > 0, 300)
	_check(scored, "rolling through the goal completes the level")

	# 4. Goal sequence: ball stops dead, camera circles, ball floats up, input ignored.
	var sequence: GoalSequence = level.get_node("GoalSequence")
	var tilt: TiltController = level.get_node("TiltController")
	var goal_position: Vector3 = ball.global_position
	var start_frame: int = Engine.get_physics_frames()
	await _wait_physics(3)
	_check(ball.freeze and ball.linear_velocity.is_zero_approx(), "ball loses all momentum at the goal")
	var yaw_travelled: float = 0.0
	var last_yaw: float = rig.global_rotation.y
	var max_tilt: float = 0.0
	var max_rise: float = 0.0
	var max_drift: float = 0.0
	while _respawn_count < 3 and Engine.get_physics_frames() - start_frame < 600:
		await physics_frame
		yaw_travelled += absf(angle_difference(last_yaw, rig.global_rotation.y))
		last_yaw = rig.global_rotation.y
		if sequence.is_playing:
			max_tilt = maxf(max_tilt, tilt.tilt_basis.get_euler().length())
			max_rise = maxf(max_rise, ball.global_position.y - goal_position.y)
			max_drift = maxf(max_drift, Vector2(ball.global_position.x - goal_position.x,
				ball.global_position.z - goal_position.z).length())
	Input.action_release("tilt_forward")
	_check(max_drift < 0.05, "ball stays in place horizontally (drift %.3f m)" % max_drift)
	_check(absf(max_rise - sequence.float_height) < 0.3,
		"ball floats up %.1f m (rose %.2f m)" % [sequence.float_height, max_rise])
	var elapsed: float = (Engine.get_physics_frames() - start_frame) / 60.0
	_check(rad_to_deg(yaw_travelled) > 330.0,
		"camera circles the ball (%.0f°)" % rad_to_deg(yaw_travelled))
	_check(max_tilt < 0.001, "tilt input is ignored during the sequence")
	_check(absf(elapsed - sequence.get_total_duration()) < 0.25,
		"sequence lasts about %.1f s (took %.2f s)" % [sequence.get_total_duration(), elapsed])

	await _wait_physics(2)
	_check(_respawn_count == 3 and ball.global_position.distance_to(SPAWN) < 0.1,
		"stage restarts at spawn after the goal")
	_check(not ball.freeze, "ball is back under physics after restart")
	_check(_fell_count == 1, "no extra fall events (%d)" % _fell_count)

	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


## Waits up to max_frames physics frames for condition; returns whether it became true.
func _wait_until(condition: Callable, max_frames: int) -> bool:
	for _i in max_frames:
		if condition.call():
			return true
		await physics_frame
	return condition.call()


func _wait_physics(frames: int) -> void:
	for _i in frames:
		await physics_frame


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
