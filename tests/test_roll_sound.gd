extends SceneTree
## Headless check for the rolling sound: one step after the other, faster the
## faster the ball rolls, and none at rest, in the air or while the ball is held.
## Run: godot --headless --path . --script res://tests/test_roll_sound.gd

const Stages := preload("res://tests/stage_fixtures.gd")

var _failures: int = 0
var _steps: int = 0


func _initialize() -> void:
	await process_frame
	var level: Level = Stages.basic()
	root.add_child(level)
	level.level_timer.time_limit = 999.0
	var ball: Ball = level.get_node("Ball")
	var sound: RollSound = ball.get_node("RollSound")
	sound.stepped.connect(func() -> void: _steps += 1)
	await _wait_physics(60)

	_steps = 0
	await _wait_physics(60)
	_check(_steps == 0, "silent at rest (%d)" % _steps)

	# Rolling at a steady speed.
	ball.flat_ground_deceleration = 0.0
	var counts: Array[int] = []
	for speed: float in [2.0, 8.0, 20.0]:
		ball.reset_to(Transform3D(Basis.IDENTITY, Vector3(6.5, ball.ball_radius, 18.0)))
		await ball.teleported
		ball.linear_velocity = Vector3(0.0, 0.0, -speed)
		ball.angular_velocity = Vector3(-speed / ball.ball_radius, 0.0, 0.0)
		_steps = 0
		await _wait_physics(60)
		counts.append(_steps)
	_check(counts[0] >= 1 and counts[0] < counts[1] and counts[1] < counts[2], "more steps per second the faster it rolls (%s)" % [counts])
	_check(sound.stream == sound.step_sound and sound.bus == &"Sounds", "plays the step sound on the Sounds bus")

	# Spinning in the air.
	ball.reset_to(Transform3D(Basis.IDENTITY, Vector3(6.5, 12.0, 10.0)))
	await ball.teleported
	ball.angular_velocity = Vector3(-20.0, 0.0, 0.0)
	await _wait_physics(5)
	_steps = 0
	await _wait_physics(30)
	_check(_steps == 0 and not ball.is_on_ground(), "silent in the air (%d)" % _steps)

	ball.hold_still()
	await _wait_physics(5)
	_steps = 0
	await _wait_physics(30)
	_check(_steps == 0, "silent while held (%d)" % _steps)

	level.free()
	for _i in 10:
		await process_frame
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _wait_physics(ticks: int) -> void:
	for _i in ticks:
		await physics_frame


func _check(condition: bool, description: String) -> void:
	print("  %s  %s" % ["ok  " if condition else "FAIL", description])
	if not condition:
		_failures += 1
