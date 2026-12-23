extends SceneTree
## Headless check for wall crashes (fast wall hit -> hop, kept spin, character
## out of control until it lands; slow hits, landings and bumpers don't crash).
## Run: godot --headless --path . --script res://tests/test_crash.gd

const Stages := preload("res://tests/stage_fixtures.gd")

var _failures: int = 0
var _crashes: int = 0
var _ball: Ball
var _crate: Node3D


func _initialize() -> void:
	var level: Level = Stages.basic()
	root.add_child(level)
	level.level_timer.time_limit = 999.0
	_ball = level.get_node("Ball")
	_crate = level.get_node("Stage/Crate1")
	var character: BallCharacter = _ball.get_node("Character")
	_ball.crashed.connect(func(_at: Vector3, _normal: Vector3, _strength: float) -> void: _crashes += 1)
	await _wait_physics(30)

	# 1. A fast roll into a crate is a crash: the ball pops up, keeps spinning,
	#    and the character tumbles until the ball is back on the ground.
	await _roll_into_crate(14.0)
	var spin_before: float = _ball.angular_velocity.length()
	var top_y: float = _ball.global_position.y
	var lowest_spin: float = INF
	var tumbling_frames: int = 0
	var crash_frame: int = -1
	var air_frames: int = 0
	for frame in 120:
		await physics_frame
		if _crashes > 0 and crash_frame < 0:
			crash_frame = frame
		if crash_frame >= 0 and frame <= crash_frame + 20:
			lowest_spin = minf(lowest_spin, _ball.angular_velocity.length())
		top_y = maxf(top_y, _ball.global_position.y)
		if not _ball.is_on_ground():
			air_frames += 1
			if character.is_rolling():
				tumbling_frames += 1
	_check(_crashes == 1, "fast wall hit is one crash (%d)" % _crashes)
	_check(top_y > _ball.ball_radius + 0.5, "crash pops the ball up (peak %.2f m above the floor)"
		% (top_y - _ball.ball_radius))
	_check(lowest_spin > spin_before, "ball keeps spinning after the crash (%.1f of %.1f rad/s)"
		% [lowest_spin, spin_before])
	_check(air_frames > 10 and tumbling_frames == air_frames,
		"character stays out of control for the whole hop (%d of %d air frames)" % [tumbling_frames, air_frames])
	_check(_ball.is_on_ground() and not character.is_crash_tumbling(), "crash tumble ends once the ball lands")

	# 2. A slow bump into the same wall is only an impact, not a crash.
	_crashes = 0
	await _roll_into_crate(5.0)
	await _wait_physics(40)
	_check(_crashes == 0, "slow wall hit is not a crash (%d)" % _crashes)

	# 3. A hard landing is never a crash, however fast.
	_crashes = 0
	_ball.reset_to(Transform3D(Basis.IDENTITY, Vector3(0.0, 6.0, 10.0)))
	await _ball.teleported
	await _wait_physics(60)
	_check(_crashes == 0, "hard landing is not a crash (%d)" % _crashes)

	# 4. Bodies in the crash_ignore group (bumpers) never crash.
	var bumper: Bumper = (load("res://scenes/stage_parts/bumper.tscn") as PackedScene).instantiate()
	root.add_child(bumper)
	_check(bumper.is_in_group(_ball.crash_ignore_group), "bumpers join the crash_ignore group")
	bumper.queue_free()
	_crashes = 0
	_crate.add_to_group(_ball.crash_ignore_group)
	await _roll_into_crate(14.0)
	await _wait_physics(40)
	_check(_crashes == 0, "fast hit on a crash_ignore body is not a crash (%d)" % _crashes)

	# 5. However fast the crash, it's a big hop with a limited knockback, and
	#    harder hits hop higher. Steering over the wall during the hop is fine;
	#    the crash alone must not carry the ball over.
	var hop_slow: float = 0.0
	for wall_height: float in [0.6, 1.0, 2.5]:
		for hold_forward: bool in [false, true]:
			for speed: float in [12.0, 25.0]:
				var result: Vector3 = await _crash_into_wall(wall_height, speed, hold_forward)
				var label: String = "%.1f m wall at %.0f m/s%s" % [wall_height, speed,
					", holding forward" if hold_forward else ""]
				var stays: bool = result.z > -0.5 or hold_forward
				_check(result.x < 6.0 and stays and result.y > 1.0 and result.y < 3.5,
					"%s: back %.1f m, up %.1f m" % [label, result.x, result.y])
				if wall_height == 2.5 and not hold_forward:
					if speed < 20.0:
						hop_slow = result.y
					else:
						_check(result.y > hop_slow, "harder crash hops higher (%.2f m, then %.2f m)" % [hop_slow, result.y])

	# 6. Landing right in front of a wall at full speed still counts as a crash.
	var missed: int = 0
	var furthest: float = 0.0
	for i in 12:
		var landing: Vector3 = await _crash_into_wall(2.5, 28.0, false, 0.2 + i * 0.1)
		if _crashes == 0:
			missed += 1
		else:
			furthest = maxf(furthest, landing.x)
	_check(missed == 0 and furthest < 6.0,
		"landing just before the wall still crashes (%d of 12 missed, back %.1f m)" % [missed, furthest])

	# Let the audio server release the impact clanks before quitting.
	(_ball.get_node("ImpactFeedback/ImpactSound") as AudioStreamPlayer3D).stop()
	for _i in 10:
		await process_frame

	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


## Puts the ball 3 m from the crate's side, rolling (not sliding) into it at `speed`.
func _roll_into_crate(speed: float) -> void:
	_ball.reset_to(Transform3D(Basis.IDENTITY,
		Vector3(_crate.global_position.x - 3.0, _ball.ball_radius, _crate.global_position.z)))
	await _ball.teleported
	await _wait_physics(3)
	var velocity := Vector3(speed, 0.0, 0.0)
	_ball.linear_velocity = velocity
	_ball.angular_velocity = Vector3.UP.cross(velocity) / _ball.ball_radius


## Rolls the ball straight into a wall off to the side of the stage. Returns
## how far back it was pushed (x), how high it hopped (y) and the furthest it
## got past the wall's face (z, negative = through or over). With a drop
## height it comes in falling, to land at a different distance from the wall.
func _crash_into_wall(wall_height: float, speed: float, hold_forward: bool,
		drop_height: float = 0.0) -> Vector3:
	var pad: NarrowBridge = (load("res://scenes/stage_parts/narrow_bridge.tscn") as PackedScene).instantiate()
	pad.length = 60.0
	pad.width = 20.0
	pad.position = Vector3(100.0, 0.0, 40.0)
	var wall: GuardRail = (load("res://scenes/stage_parts/guard_rail.tscn") as PackedScene).instantiate()
	wall.length = 20.0
	wall.height = wall_height
	wall.position = Vector3(110.0, 0.0, -0.1)  # its face is at z = 0
	wall.rotation_degrees.y = 90.0
	root.add_child(pad)
	root.add_child(wall)
	_ball.reset_to(Transform3D(Basis.IDENTITY, Vector3(100.0, _ball.ball_radius + drop_height, 5.0)))
	await _ball.teleported
	_ball.linear_velocity = Vector3(0.0, -6.0 if drop_height > 0.0 else 0.0, -speed)
	_ball.angular_velocity = Vector3(-speed / _ball.ball_radius, 0.0, 0.0)
	if hold_forward:
		_ball.set_gravity_direction(Vector3.DOWN.rotated(Vector3.RIGHT, deg_to_rad(23.0)))
	_crashes = 0
	var result := Vector3(0.0, 0.0, INF)
	for _i in 150:
		await physics_frame
		if _crashes == 0:
			continue
		result.x = maxf(result.x, _ball.global_position.z - _ball.ball_radius)
		result.y = maxf(result.y, _ball.global_position.y - _ball.ball_radius)
		result.z = minf(result.z, _ball.global_position.z)
	_ball.set_gravity_direction(Vector3.DOWN)
	pad.free()
	wall.free()
	return result if _crashes > 0 else Vector3(INF, INF, -INF)


func _wait_physics(frames: int) -> void:
	for _i in frames:
		await physics_frame


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
