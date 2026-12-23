extends SceneTree
## Headless check for step 1 (tilt -> gravity -> rolling ball).
## Run: godot --headless --path . --script res://tests/test_ball_roll.gd

const Stages := preload("res://tests/stage_fixtures.gd")

var _failures: int = 0


func _initialize() -> void:
	var stage: Node = Stages.basic()
	root.add_child(stage)
	var ball: Ball = stage.get_node("Ball")

	# 1. No input: ball settles on the floor and stays put.
	await _wait_physics(60)
	var rest_position: Vector3 = ball.global_position
	_check(absf(rest_position.y - ball.ball_radius) < 0.05,
		"ball rests on floor (y=%.3f, radius %.2f)" % [rest_position.y, ball.ball_radius])
	_check(Vector2(rest_position.x, rest_position.z - 14.0).length() < 0.1,
		"ball stays still without input (pos=%s)" % rest_position)

	# 2. Tilt forward: ball rolls away from the camera (-Z) and actually spins.
	Input.action_press("tilt_forward")
	await _wait_physics(120)
	Input.action_release("tilt_forward")
	var forward_position: Vector3 = ball.global_position
	var travelled: float = rest_position.z - forward_position.z
	_check(travelled > 2.0, "forward tilt rolls ball forward (travelled %.2f m)" % travelled)
	_check(forward_position.y > 0.4, "ball did not sink through floor (y=%.3f)" % forward_position.y)
	_check(ball.angular_velocity.length() > 1.0,
		"ball is rolling, not sliding (spin %.2f rad/s)" % ball.angular_velocity.length())

	# 3. Release on flat ground: momentum carries on briefly, then the ball brakes to a stop.
	await _wait_physics(30)
	var coast_speed: float = _ground_speed(ball)
	_check(coast_speed > 2.0, "momentum kept right after release (%.2f m/s)" % coast_speed)
	await _wait_physics(210)
	var settled_speed: float = _ground_speed(ball)
	_check(settled_speed < 0.2, "ball brakes to a stop on flat ground (%.2f m/s)" % settled_speed)

	# 4. Tilt right: ball rolls toward +X.
	var x_before: float = ball.global_position.x
	Input.action_press("tilt_right")
	await _wait_physics(45)
	Input.action_release("tilt_right")
	var drift: float = ball.global_position.x - x_before
	_check(drift > 0.3, "right tilt pushes ball right (drift %.2f m)" % drift)

	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _wait_physics(frames: int) -> void:
	for _i in frames:
		await physics_frame


## Horizontal speed (ignores the one-tick gravity the floor cancels each step).
func _ground_speed(ball: RigidBody3D) -> float:
	return Vector2(ball.linear_velocity.x, ball.linear_velocity.z).length()


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
