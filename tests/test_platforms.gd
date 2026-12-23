extends SceneTree
## Headless check for step 4b (rotating, oscillating, rocking platforms and the seesaw).
## Run: godot --headless --path . --script res://tests/test_platforms.gd

const Stages := preload("res://tests/stage_fixtures.gd")

var _failures: int = 0
var _ball: Ball


func _initialize() -> void:
	var level: Node = Stages.platforms()
	root.add_child(level)
	_ball = level.get_node("Ball")
	var slider: OscillatingPlatform = level.get_node("Stage/SideSlider")
	var turntable: RotatingPlatform = level.get_node("Stage/Turntable")
	var rocker: TiltingPlatform = level.get_node("Stage/RockingPlatform")
	var elevator: OscillatingPlatform = level.get_node("Stage/Elevator")
	var board: SeesawBoard = level.get_node("Stage/Seesaw/Board")
	await _wait_physics(5)

	# 1. Scripted motion over one slider cycle (5 s).
	var x_min: float = INF
	var x_max: float = -INF
	var y_min: float = INF
	var y_max: float = -INF
	var rock_max: float = 0.0
	var spin_start: Basis = turntable.global_basis
	for frame in 300:
		await physics_frame
		x_min = minf(x_min, slider.global_position.x)
		x_max = maxf(x_max, slider.global_position.x)
		y_min = minf(y_min, elevator.global_position.y)
		y_max = maxf(y_max, elevator.global_position.y)
		rock_max = maxf(rock_max, rad_to_deg(rocker.global_basis.y.angle_to(Vector3.UP)))
		if frame == 59:
			var spun: float = rad_to_deg(spin_start.x.angle_to(turntable.global_basis.x))
			_check(absf(spun - 30.0) < 2.0, "turntable spins 30°/s (%.1f° in 1 s)" % spun)
	_check(absf(x_min + 3.0) < 0.1 and absf(x_max - 3.0) < 0.1,
		"slider travels x -3..3 (%.2f..%.2f)" % [x_min, x_max])
	_check(absf((y_max - y_min) - 3.0) < 0.1, "elevator travels 3 m (%.2f m)" % (y_max - y_min))
	_check(absf(rock_max - 15.0) < 0.5, "rocking platform tilts ±15° (max %.1f°)" % rock_max)

	# 2. The slider carries a ball sitting on it.
	await _place_ball(slider.global_position + Vector3(0.0, 0.75, 0.0))
	var slider_start: Vector3 = slider.global_position
	var offset_start: Vector3 = _ball.global_position - slider.global_position
	await _wait_physics(90)
	var slider_moved: float = slider.global_position.distance_to(slider_start)
	var offset_drift: float = (_ball.global_position - slider.global_position - offset_start).length()
	_check(slider_moved > 1.0 and offset_drift < 0.5,
		"slider carries the ball (slider moved %.2f m, ball slipped %.2f m)" % [slider_moved, offset_drift])

	# 3. The turntable carries the ball around with it.
	var center: Vector3 = turntable.global_position
	await _place_ball(center + Vector3(2.0, 0.75, 0.0))
	var start_angle: float = atan2(_ball.global_position.z - center.z, _ball.global_position.x - center.x)
	await _wait_physics(120)
	var end_angle: float = atan2(_ball.global_position.z - center.z, _ball.global_position.x - center.x)
	var carried: float = rad_to_deg(absf(angle_difference(start_angle, end_angle)))
	_check(carried > 40.0 and _ball.global_position.y > 0.0,
		"turntable carries the ball around (%.0f° in 2 s)" % carried)

	# 4. The rocking platform rolls a resting ball sideways.
	await _place_ball(rocker.global_position + Vector3(0.0, 0.75, 0.0))
	var rock_x: float = _ball.global_position.x
	await _wait_physics(90)
	_check(absf(_ball.global_position.x - rock_x) > 0.5,
		"rocking platform rolls the ball (%.2f m sideways)" % absf(_ball.global_position.x - rock_x))

	# 5. The elevator lifts a ball to the goal pad height.
	await _wait_until(func() -> bool: return elevator.global_position.y < -1.2, 400)
	await _place_ball(elevator.global_position + Vector3(0.0, 0.75, 0.0))
	await _wait_until(func() -> bool: return elevator.global_position.y > 1.7, 400)
	await _wait_physics(5)
	_check(_ball.global_position.y > 2.2, "elevator lifts the ball (ball y %.2f)" % _ball.global_position.y)

	# 6. The seesaw tips toward the ball's weight, then rebalances once it leaves.
	_check(absf(rad_to_deg(board.get_tilt_angle())) < 0.5, "seesaw rests level")
	await _place_ball(board.global_position + Vector3(0.0, 0.75, 3.5))
	await _wait_physics(60)
	var tipped: float = rad_to_deg(board.get_tilt_angle())
	var near_end_drop: float = board.global_position.y - board.to_global(Vector3(0.0, 0.0, 4.0)).y
	_check(absf(tipped) > 5.0 and near_end_drop > 0.5,
		"seesaw tips toward the ball (%.1f°, near end down %.2f m)" % [tipped, near_end_drop])
	_check(absf(tipped) <= board.max_tilt_degrees + 1.0,
		"hinge limit holds (%.1f° ≤ %.0f°)" % [absf(tipped), board.max_tilt_degrees])
	await _place_ball(Vector3(0.0, 0.5, 2.0))
	await _wait_physics(180)
	_check(absf(rad_to_deg(board.get_tilt_angle())) < 1.5,
		"seesaw rebalances after the ball leaves (%.2f°)" % rad_to_deg(board.get_tilt_angle()))
	var pivot_drift: float = board.global_position.distance_to(Vector3(0.0, -0.2, -29.0))
	_check(pivot_drift < 0.05, "seesaw stays on its pivot (drift %.3f m)" % pivot_drift)

	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _place_ball(at: Vector3) -> void:
	_ball.reset_to(Transform3D(Basis.IDENTITY, at))
	await _ball.teleported
	await _wait_physics(2)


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
