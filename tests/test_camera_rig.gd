extends SceneTree
## Headless check for step 2 (camera rig follow, yaw, visual tilt, camera-relative input).
## Run: godot --headless --path . --script res://tests/test_camera_rig.gd

const Stages := preload("res://tests/stage_fixtures.gd")

var _failures: int = 0


func _initialize() -> void:
	var stage: Node = Stages.basic()
	root.add_child(stage)
	var ball: Ball = stage.get_node("Ball")
	var rig: CameraRig = stage.get_node("CameraRig")
	var pivot: Node3D = rig.get_node("TiltPivot")
	var camera: Camera3D = rig.get_node("TiltPivot/Camera3D")

	# 1. At rest the camera sits behind and above the ball, untilted.
	await _wait_physics(30)
	var to_camera: Vector3 = camera.global_position - ball.global_position
	_check(to_camera.z > 3.0 and to_camera.y > 1.5,
		"camera starts behind and above the ball (offset %s)" % to_camera)
	_check(pivot.basis.is_equal_approx(Basis.IDENTITY), "no visual tilt without input")

	# 2. Tilting forward: the view tilts and the camera keeps up with the ball.
	Input.action_press("tilt_forward")
	await _wait_physics(60)
	var tilt_angle: float = rad_to_deg(pivot.global_basis.y.angle_to(Vector3.UP))
	_check(tilt_angle > 5.0, "view tilts with the stage (%.1f°)" % tilt_angle)
	var lag: float = _flat(rig.global_position - ball.global_position).length()
	_check(lag < 2.5, "rig keeps up with a rolling ball (lag %.2f m)" % lag)
	Input.action_release("tilt_forward")

	# 3. Rolling right turns the camera to face +X.
	await _wait_physics(180)  # let the ball brake to a stop
	var yaw_before: float = rig.global_rotation.y
	Input.action_press("tilt_right")
	await _wait_physics(72)
	Input.action_release("tilt_right")
	var yaw_turned: float = rad_to_deg(angle_difference(yaw_before, rig.global_rotation.y))
	_check(yaw_turned < -10.0, "camera swings toward the travel direction (yaw %.1f°)" % yaw_turned)

	# 4. Input is camera-relative: "forward" pushes along the camera's facing.
	ball.reset_to(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, 0.0)))
	await _wait_physics(5)
	var camera_forward: Vector3 = _flat(-rig.global_basis.z).normalized()
	Input.action_press("tilt_forward")
	await _wait_physics(30)
	Input.action_release("tilt_forward")
	var push: Vector3 = _flat(ball.linear_velocity).normalized()
	_check(push.dot(camera_forward) > 0.9,
		"forward input follows camera facing (alignment %.2f)" % push.dot(camera_forward))

	# 5. A focus: it steps back and faces it, whichever way the ball rolls, until it's over.
	var giant := Node3D.new()
	root.add_child(giant)
	giant.global_position = ball.global_position + Vector3(0.0, 0.0, 20.0)
	rig.focus_on(giant)
	Input.action_press("tilt_right")
	await _wait_physics(100)
	Input.action_release("tilt_right")
	await _wait_physics(60)
	_check(absf(rig.global_basis.z.signed_angle_to(_flat(rig.global_position - giant.global_position), Vector3.UP)) < 0.2, "a focus turns the view")
	_check(camera.position.z > rig.follow_distance + 2.0, "and moves it back (%.1f m)" % camera.position.z)
	rig.look(0.8)
	var chosen: float = rig.global_rotation.y
	await _wait_physics(20)
	_check(absf(angle_difference(chosen, rig.global_rotation.y)) > 0.5 or absf(rig.global_basis.z.signed_angle_to(_flat(rig.global_position - giant.global_position), Vector3.UP)) > 0.5, "the player can still turn it")
	var level_height: float = camera.position.y
	rig.focus_on(giant, true, 0.5)
	await _wait_physics(90)
	var half_height: float = camera.position.y
	rig.focus_on(giant, true)
	await _wait_physics(90)
	_check(level_height + 2.0 < half_height and half_height + 2.0 < camera.position.y, "from above, or only part of the way (%.1f, %.1f, %.1f m)" % [level_height, half_height, camera.position.y])
	giant.free()
	await _wait_physics(90)
	_check(absf(camera.position.z - rig.follow_distance) < 0.1, "close again once it's gone")

	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _flat(vector: Vector3) -> Vector3:
	return Vector3(vector.x, 0.0, vector.z)


func _wait_physics(frames: int) -> void:
	for _i in frames:
		await physics_frame


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
