extends SceneTree
## Headless check for turning the camera: its buttons turn it, "forward"
## turns with it, it holds the player's view for a while and then eases back
## behind the ball, and it leaves menus, messages and cutscenes alone.
## Run: godot --headless --path . --script res://tests/test_camera_look.gd

const Stages := preload("res://tests/stage_fixtures.gd")

var _failures: int = 0
var _level: Level
var _ball: Ball
var _rig: CameraRig
var _look: CameraLook


func _initialize() -> void:
	_level = Stages.basic()
	root.add_child(_level)
	_ball = _level.ball
	_rig = _level.camera_rig
	_look = _rig.get_node("CameraLook")
	while _level.state != Level.State.PLAYING:
		await physics_frame
	await _test_turning()
	await _test_steering()
	await _test_following()
	await _test_center()
	await _test_elsewhere()
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _test_turning() -> void:
	print("  -- turning")
	await _start_over()
	Input.action_press(&"camera_right")
	await _wait(60)
	Input.action_release(&"camera_right")
	var turned: float = _get_yaw()
	_check(turned < -90.0, "right turns the view right, also with the ball at rest (%.0f°)" % turned)
	await _wait(20)
	turned = _get_yaw()
	await _wait(240)
	_check(absf(_get_yaw() - turned) < 0.5, "and it stays while the ball rests")
	await _start_over()
	Input.action_press(&"camera_left")
	await _wait(30)
	Input.action_release(&"camera_left")
	_check(_get_yaw() > 30.0, "left turns it left (%.0f°)" % _get_yaw())
	await _wait(30)  # it comes to a gentle stop
	await _start_over()
	var motion := InputEventMouseMotion.new()
	motion.screen_relative = Vector2(300, 200)
	motion.relative = motion.screen_relative
	Input.parse_input_event(motion)
	await _wait(5)
	_check(absf(_get_yaw()) < 0.5, "the mouse doesn't")


func _test_steering() -> void:
	print("  -- steering")
	await _start_over()
	_rig.look(deg_to_rad(90.0))
	await _wait(2)
	Input.action_press(&"tilt_forward")
	await _wait(45)
	Input.action_release(&"tilt_forward")
	var way: Vector3 = _ball.linear_velocity.normalized()
	_check(way.x > 0.9, "forward is where the camera looks (%s)" % way)


func _test_following() -> void:
	print("  -- following")
	await _start_over()
	_rig.look(deg_to_rad(60.0))
	_roll()
	await _wait(60)
	_roll()
	_check(absf(_get_yaw() + 60.0) < 1.0, "holds the player's view at first (%.0f°)" % _get_yaw())
	var last: float = _get_yaw()
	var largest: float = 0.0
	for _i in 300:
		_roll()
		await physics_frame
		largest = maxf(largest, absf(_get_yaw() - last))
		last = _get_yaw()
	_check(absf(_get_yaw()) < 5.0, "then back behind the ball (%.0f°)" % _get_yaw())
	_check(largest < 2.5, "without a jerk (at most %.1f° a frame)" % largest)
	await _start_over()
	_rig.auto_follow = false
	_rig.look(deg_to_rad(60.0))
	for _i in 300:
		_roll()
		await physics_frame
	_check(absf(_get_yaw() + 60.0) < 1.0, "not when turned off")
	_rig.auto_follow = true


func _test_center() -> void:
	print("  -- behind the ball")
	await _start_over()
	_rig.look(deg_to_rad(150.0))
	await _wait(5)
	await _press_center()
	await _wait(60)
	_check(absf(_get_yaw()) < 1.0, "at rest: the way it faced (%.1f°)" % _get_yaw())
	await _start_over()
	_rig.look(deg_to_rad(150.0))
	for i in 40:
		_ball.linear_velocity = Vector3(4.0, 0.0, 0.0)
		if i == 5:
			await _press_center()
		await physics_frame
	_check(absf(_get_yaw() + 90.0) < 3.0, "rolling: the way it goes (%.1f°)" % _get_yaw())


func _test_elsewhere() -> void:
	print("  -- hands off")
	await _start_over()
	paused = true
	await _try_to_turn()
	paused = false
	_check(absf(_get_yaw()) < 0.5, "doesn't turn while paused")
	_rig.start_orbit(0.0)
	await _try_to_turn()
	_check(absf(_get_yaw()) < 0.5, "nor in the goal's celebration")
	_rig.stop_orbit()
	_rig.show_scripted_transform(_rig.get_view())
	await _try_to_turn()
	_rig.snap_to_target()
	_check(absf(_get_yaw()) < 0.5, "nor in a cutscene")
	_rig.look(1.0)
	_level.respawn_ball()
	while _level.state != Level.State.PLAYING:
		await physics_frame
	await _wait(2)
	_check(absf(_get_yaw()) < 0.5, "a respawn sets it straight")
	_level.free()
	for _i in 10:
		await process_frame


## At rest in the middle, facing -Z.
func _start_over() -> void:
	_ball.reset_to(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, 8.0)))
	await _ball.teleported
	_rig.snap_to_target(0.0)
	await _wait(10)


func _roll() -> void:
	_ball.linear_velocity = Vector3(0.0, _ball.linear_velocity.y, -4.0)
	if _ball.global_position.z < 2.0:
		_ball.reset_to(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, 8.0)))



func _try_to_turn() -> void:
	Input.action_press(&"camera_right")
	await _wait(20)
	Input.action_release(&"camera_right")
	await _wait(20)


func _press_center() -> void:
	var press := InputEventKey.new()
	press.physical_keycode = KEY_R
	press.pressed = true
	Input.parse_input_event(press)
	await _wait(1)


## Degrees to the left of -Z.
func _get_yaw() -> float:
	return rad_to_deg(wrapf(_rig.global_rotation.y, -PI, PI))


func _wait(frames: int) -> void:
	for _i in frames:
		await physics_frame


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
