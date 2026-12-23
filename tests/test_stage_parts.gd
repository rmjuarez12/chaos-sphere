extends SceneTree
## Headless check for step 4c, part 1 (slope, guard rail, bumper, narrow bridges,
## camera wall avoidance).
## Run: godot --headless --path . --script res://tests/test_stage_parts.gd

const Stages := preload("res://tests/stage_fixtures.gd")

var _failures: int = 0
var _ball: Ball


func _initialize() -> void:
	var level: Node = Stages.stage_parts()
	root.add_child(level)
	_ball = level.get_node("Ball")
	var rig: CameraRig = level.get_node("CameraRig")
	var camera: Camera3D = rig.get_node("TiltPivot/Camera3D")
	var slope: Slope = level.get_node("Stage/Slope")
	var bumper: Bumper = level.get_node("Stage/Bumper3")
	var straight: NarrowBridge = level.get_node("Stage/StraightBridge")
	var curved: NarrowBridge = level.get_node("Stage/CurvedBridge")
	var back_wall: GuardRail = level.get_node("Stage/BackWall")
	# The level stops the timer only on goal / fall; keep it from expiring mid-test.
	(level.get_node("LevelTimer") as LevelTimer).time_limit = 999.0
	await _wait_physics(10)

	# 1. Camera: the back wall sits between the spawn and the camera's usual spot.
	var full_distance: float = Vector2(rig.follow_distance, rig.follow_height - rig.look_height).length()
	var wall_front_z: float = back_wall.global_position.z - back_wall.thickness * 0.5
	var look_point: Vector3 = _ball.global_position + Vector3.UP * rig.look_height
	var pulled_distance: float = camera.global_position.distance_to(look_point)
	_check(camera.global_position.z < wall_front_z,
		"camera stays in front of the back wall (camera z %.2f, wall face %.2f)"
		% [camera.global_position.z, wall_front_z])
	_check(pulled_distance < full_distance - 1.0,
		"camera is pulled in by the wall (%.2f m of %.2f m)" % [pulled_distance, full_distance])

	# 2. Camera eases back out to full distance once the wall is out of the way.
	await _place_ball(Vector3(0.0, slope.get_end_position().y + slope.global_position.y + 0.5, -15.0))
	await _wait_physics(180)
	look_point = _ball.global_position + Vector3.UP * rig.look_height
	var released_distance: float = camera.global_position.distance_to(look_point)
	_check(absf(released_distance - full_distance) < 0.1,
		"camera returns to full distance in the open (%.2f m)" % released_distance)

	# 3. Slope: the end point matches the geometry, and a ball on it rolls downhill.
	var slope_end: Vector3 = slope.to_global(slope.get_end_position())
	var surface_y: float = _floor_height_at(slope_end + Vector3(0.0, 0.0, 0.05))
	_check(absf(surface_y - slope_end.y) < 0.02,
		"slope's top edge is where get_end_position says (%.3f vs %.3f)" % [surface_y, slope_end.y])
	var slope_middle: Vector3 = slope.to_global(slope.get_end_position() * 0.5)
	await _place_ball(slope_middle + Vector3.UP * 0.55)
	var start_z: float = _ball.global_position.z
	await _wait_physics(45)
	_check(_ball.global_position.z > start_z + 0.5 and _ball.global_position.y > 0.0,
		"ball rolls down the slope (%.2f m back toward the start)" % (_ball.global_position.z - start_z))

	# 4. Guard rail: a ball thrown at the side rail bounces back and stays on the pad.
	await _place_ball(Vector3(2.0, 0.5, 0.0))
	_ball.linear_velocity = Vector3(10.0, 0.0, 0.0)
	await _wait_physics(40)
	_check(_ball.global_position.x < 5.0 and _ball.global_position.y > 0.3,
		"right rail stops the ball (x %.2f, y %.2f)" % [_ball.global_position.x, _ball.global_position.y])
	_check(_ball.linear_velocity.x < 0.0,
		"ball bounces back off the rail (vx %.2f)" % _ball.linear_velocity.x)

	# 5. Bumper: a slow ball rolling into it is kicked away at push_speed.
	var kicks: Array[int] = [0]
	bumper.bumped.connect(func(_b: Ball) -> void: kicks[0] += 1)
	var bumper_top: float = bumper.global_position.y
	await _place_ball(bumper.global_position + Vector3(0.0, 0.5, 2.5))
	_ball.linear_velocity = Vector3(0.0, 0.0, -6.0)
	await _wait_until(func() -> bool: return kicks[0] > 0, 120)
	await _wait_physics(2)
	var away_speed: float = _ball.linear_velocity.z
	_check(kicks[0] == 1, "bumper kicks once on contact (%d kick(s))" % kicks[0])
	_check(away_speed > bumper.push_speed * 0.8,
		"ball leaves at about push_speed (%.1f of %.1f m/s)" % [away_speed, bumper.push_speed])

	# 6. Bumper: a ball placed resting against it is pushed off too.
	kicks[0] = 0
	await _place_ball(bumper.global_position + Vector3(bumper.radius + 0.55, 0.5, 0.0))
	await _wait_physics(10)
	_check(kicks[0] >= 1 and _ball.global_position.x > bumper.global_position.x + bumper.radius + 1.0,
		"resting ball is pushed away (%d kick(s), %.2f m out)"
		% [kicks[0], _ball.global_position.x - bumper.global_position.x])
	_check(absf(_ball.global_position.y - (bumper_top + _ball.ball_radius)) < 0.2, "kick stays along the floor")

	# 7. Straight bridge: a ball resting on it stays on top.
	await _place_ball(straight.to_global(Vector3(0.0, _ball.ball_radius, -straight.length * 0.5)))
	await _wait_physics(30)
	_check(absf(_ball.global_position.y - (straight.global_position.y + _ball.ball_radius)) < 0.05,
		"ball rests on the straight bridge (y %.2f)" % _ball.global_position.y)

	# 8. Curved bridge: walkway is solid along the curve and ends where get_end_transform says.
	var probes_ok: bool = true
	for i in 9:
		var along: Vector3 = curved.to_global(curved._centre_line_transform(curved.length * i / 8.0).origin)
		var height: float = _floor_height_at(along)
		if absf(height - curved.global_position.y) > 0.02:
			probes_ok = false
			print("    curve gap near %s (floor %.3f)" % [along, height])
	_check(probes_ok, "curved bridge is continuous along its centre line")
	var end: Transform3D = curved.global_transform * curved.get_end_transform()
	var goal_pad_edge_y: float = _floor_height_at(end.origin - end.basis.z * 0.3)
	_check(absf(goal_pad_edge_y - end.origin.y) < 0.02,
		"curved bridge ends at the goal pad edge (%s)" % end.origin)
	_check(end.basis.z.dot(Vector3.LEFT) > 0.99, "curved bridge turns 90° right (end faces +X)")

	# 9. Goal sequence: the orbiting camera ignores the goal posts (no pull-in).
	var goal: Node3D = level.get_node("Goal")
	var level_script: Level = level as Level
	var sequence: GoalSequence = level.get_node("GoalSequence")
	await _place_ball(goal.global_position + Vector3(-1.6, 0.5, 0.0))
	_ball.linear_velocity = Vector3(5.0, 0.0, 0.0)
	await _wait_until(func() -> bool: return level_script.state == Level.State.GOAL_REACHED, 120)
	var closest: float = INF
	for _i in int(sequence.orbit_duration * 60.0) - 6:
		await process_frame
		var orbit_look: Vector3 = _ball.global_position + Vector3.UP * rig.look_height
		closest = minf(closest, camera.global_position.distance_to(orbit_look))
	_check(level_script.state == Level.State.GOAL_REACHED and closest > full_distance - 0.15,
		"goal orbit keeps full camera distance past the posts (closest %.2f m of %.2f m)"
		% [closest, full_distance])

	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


## Height of the first solid stage surface below `at` (ray from 3 m above).
func _floor_height_at(at: Vector3) -> float:
	var space: PhysicsDirectSpaceState3D = _ball.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 3.0, at + Vector3.DOWN * 3.0, 2)
	var hit: Dictionary = space.intersect_ray(query)
	return (hit.position as Vector3).y if not hit.is_empty() else -INF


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
