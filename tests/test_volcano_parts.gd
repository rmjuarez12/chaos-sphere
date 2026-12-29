extends SceneTree
## Headless check for the volcano's parts: a rock sinks under the ball and
## floats back up, lava swallows the ball, a fire jet warns before it burns,
## a geyser throws the ball to the same spot from anywhere on it, and a lava
## tube is solid all around but open inside. A drifting rock carries the ball
## along, and nothing can stand on the brink of a lavafall. A lava lift carries the
## ball up, but its column burns; a fire wheel burns whoever it catches up with.
## The great anvil is hot, and its hammer keeps striking. In a stage, the camera stays above
## the lava while the ball sinks.
## Run: godot --headless --path . --script res://tests/test_volcano_parts.gd

const Stages := preload("res://tests/stage_fixtures.gd")

var _failures: int = 0
var _ball: Ball


func _initialize() -> void:
	await process_frame
	_ball = load("res://scenes/ball/ball.tscn").instantiate()
	_ball.position = Vector3(0.0, 0.6, 0.0)
	root.add_child(_ball)
	await _test_rock()
	await _test_drifting()
	await _test_lava_fall()
	await _test_lift()
	await _test_wheel()
	await _test_great_anvil()
	await _test_jet()
	await _test_geyser()
	await _test_tube()
	await _test_sinking()
	for _i in 60:
		await process_frame  # let sounds finish releasing before quitting
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _test_rock() -> void:
	print("  -- sinking rock and lava")
	var pool: LavaPool = load("res://scenes/stage_parts/lava_pool.tscn").instantiate()
	pool.position = Vector3(0.0, -0.45, 0.0)
	root.add_child(pool)
	var rock: SinkingRock = load("res://scenes/platforms/sinking_rock.tscn").instantiate()
	root.add_child(rock)
	var fell: Array[int] = [0]
	(pool.get_node("FallZone") as FallZone).ball_fell.connect(func(_b: Ball) -> void: fell[0] += 1)
	await _put_ball(Vector3(0.0, 0.75, 0.0))
	await _wait(60)
	_check(rock.position.y < -0.03 and rock.position.y > -0.3 and fell[0] == 0, "after a second it has hardly sunk (%.2f m)" % -rock.position.y)
	var time: float = 1.0
	while fell[0] == 0 and time < 10.0:
		await physics_frame
		time += 1.0 / 60.0
	_check(time > 2.5 and time < 4.0, "the lava gets a ball that stays on it (after %.1f s)" % time)
	await _put_ball(Vector3(20.0, 5.0, 0.0))
	await _wait(roundi(rock.rise_time * 60.0) + 10)
	_check(rock.sunk == 0.0 and rock.position.is_equal_approx(Vector3.ZERO), "then the rock floats back up")
	rock.free()
	pool.free()


func _test_drifting() -> void:
	print("  -- drifting rock")
	var rock: SinkingRock = load("res://scenes/platforms/sinking_rock.tscn").instantiate()
	rock.drift = Vector3(6.0, 0.0, 0.0)
	rock.sink_time = 9.0
	root.add_child(rock)
	await _put_ball(Vector3(0.0, 0.75, 0.0))
	await _wait(roundi(rock.drift_cycle * 0.5 * 60.0))
	_check(absf(rock.position.x - 6.0) < 0.1, "reaches the other end after half a cycle (%.1f m)" % rock.position.x)
	_check(absf(_ball.global_position.x - rock.position.x) < rock.radius and _ball.global_position.y > 0.2, "with the ball still on it")
	_check(rock.position.y > -0.2, "sunk so little that the ball can roll off (%.2f m)" % -rock.position.y)
	rock.free()


func _test_lava_fall() -> void:
	print("  -- lavafall")
	var lava_fall: LavaFall = load("res://scenes/stage_parts/lava_fall.tscn").instantiate()
	root.add_child(lava_fall)
	var fell: Array[int] = [0]
	(lava_fall.get_node("Brink") as FallZone).ball_fell.connect(func(_b: Ball) -> void: fell[0] += 1)
	await _put_ball(Vector3(0.0, 1.0, -1.5))
	await _wait(60)
	_check(fell[0] == 1, "the lava gets a ball on the brink")
	await _put_ball(Vector3(0.0, -6.0, 6.0))
	_ball.linear_velocity = Vector3(0.0, 4.0, -12.0)
	var burns: Array[int] = [0]
	lava_fall.burned.connect(func(_b: Ball) -> void: burns[0] += 1)
	var deepest: float = INF
	for _i in 40:
		await physics_frame
		deepest = minf(deepest, _ball.global_position.z)
	_check(deepest > 0.0, "and the rock behind it is solid")
	_check(burns[0] == 1 and _ball.linear_velocity.z > 3.0, "touching it burns once and throws the ball back")
	lava_fall.free()


func _test_lift() -> void:
	print("  -- lava lift")
	var ground: NarrowBridge = _add_ground()
	ground.position = Vector3(-32.05, 0.0, 30.0)  # it ends right next to the lift
	var lift: LavaLift = load("res://scenes/platforms/lava_lift.tscn").instantiate()
	root.add_child(lift)
	var burns: Array[int] = [0]
	lift.burned.connect(func(_b: Ball) -> void: burns[0] += 1)
	await _put_ball(Vector3(0.0, 0.75, 0.0))
	await _until(func() -> bool: return lift.get_height_share() > 0.999)
	await _wait(10)
	_check(absf(_ball.global_position.y - lift.rise - _ball.ball_radius) < 0.1 and burns[0] == 0, "carries the ball %.1f m up" % (_ball.global_position.y - _ball.ball_radius))
	var lava: AABB = lift._column_mesh.global_transform * lift._column_mesh.get_aabb()
	_check(absf(lava.position.y + lift.depth) < 0.05 and absf(lava.end.y - lift.rise + lift.thickness) < 0.05, "on a column that still starts where the lava is")
	await _until(func() -> bool: return lift.get_height_share() < 0.001)
	await _wait(5)
	_check(absf(_ball.global_position.y - _ball.ball_radius) < 0.1 and burns[0] == 0, "and down again, without burning it")
	await _put_ball(Vector3(-2.5, 0.75, 0.0))
	await _wait(roundi(lift.cycle_duration * 60.0))
	_check(burns[0] == 0, "nothing for a ball waiting next to it")
	await _until(func() -> bool: return lift.get_height_share() > 0.999)
	_ball.linear_velocity = Vector3(5.0, 0.0, 0.0)
	await _until(func() -> bool: return burns[0] > 0)
	await _wait(3)
	_check(burns[0] == 1 and _ball.linear_velocity.x < -3.0, "but the column burns, and throws the ball back (%.1f m/s)" % -_ball.linear_velocity.x)
	lift.free()
	ground.free()


func _test_wheel() -> void:
	print("  -- fire wheel")
	var ground: NarrowBridge = _add_ground()
	await _put_ball(Vector3(0.0, 0.75, 9.6))
	var wheel: RotatingPlatform = load("res://scenes/platforms/fire_wheel.tscn").instantiate()
	root.add_child(wheel)
	var burns: Array[int] = [0]
	for flame: String in ["FlameA", "FlameB"]:
		(wheel.get_node(flame) as FireJet).burned.connect(func(_b: Ball) -> void: burns[0] += 1)
	await _wait(300)
	_check(burns[0] == 0, "safe outside of its flames")
	await _put_ball(wheel.global_basis.z * 5.0 + Vector3.UP * 0.75)
	await _wait(60)
	_check(burns[0] == 0, "and for a moment between them")
	await _wait(150)
	_check(burns[0] >= 1, "then one catches up")
	wheel.free()
	ground.free()


func _test_great_anvil() -> void:
	print("  -- great anvil")
	var anvil: GreatAnvil = load("res://scenes/stage_parts/great_anvil.tscn").instantiate()
	root.add_child(anvil)
	var burns: Array[int] = [0]
	anvil.burned.connect(func(_b: Ball) -> void: burns[0] += 1)
	var strikes: Array[int] = [0]
	(anvil.get_node("Hammer") as TripHammer).struck.connect(func() -> void: strikes[0] += 1)
	await _put_ball(Vector3(-2.6, 8.6, 0.6))
	await _wait(90)
	_check(burns[0] == 1 and _ball.global_position.z > 1.5, "the hot metal burns the ball once and throws it off")
	await _wait(600)
	_check(strikes[0] >= 2 and strikes[0] <= 3, "the hammer strikes again and again (%d times)" % strikes[0])
	anvil.free()


func _add_ground() -> NarrowBridge:
	var ground: NarrowBridge = load("res://scenes/stage_parts/narrow_bridge.tscn").instantiate()
	ground.width = 60.0
	ground.length = 60.0
	ground.position = Vector3(0.0, 0.0, 30.0)
	root.add_child(ground)
	return ground


func _test_jet() -> void:
	print("  -- fire jet")
	var ground: NarrowBridge = load("res://scenes/stage_parts/narrow_bridge.tscn").instantiate()
	ground.width = 60.0
	ground.length = 60.0
	ground.position = Vector3(0.0, 0.0, 30.0)
	root.add_child(ground)
	var jet: FireJet = load("res://scenes/stage_parts/fire_jet.tscn").instantiate()
	root.add_child(jet)
	var burns: Array[int] = [0]
	jet.burned.connect(func(_b: Ball) -> void: burns[0] += 1)
	await _put_ball(Vector3(0.3, 0.75, 0.0))
	await _until(func() -> bool: return jet.phase == FireJet.Phase.WARNING)
	var warned: int = 0
	while jet.phase == FireJet.Phase.WARNING:
		warned += 1
		await physics_frame
	_check(burns[0] <= 1 and absf(warned / 60.0 - jet.warning_time) < 0.1, "warns for %.2f s without burning" % (warned / 60.0))
	await _wait(20)
	_check(burns[0] == 1 and _ball.linear_velocity.x > 2.0 and absf(_ball.linear_velocity.z) < 0.5, "then burns once and throws the ball out of the flame")
	await _until(func() -> bool: return jet.phase == FireJet.Phase.CALM)
	await _put_ball(Vector3(jet.radius + _ball.ball_radius, 0.75, 0.0))
	burns[0] = 0
	await _wait(200)
	_check(burns[0] == 0, "nothing next to it")
	# Lying on its side: out of the flame, not along it.
	jet.rotation.x = PI * 0.5
	jet.position = Vector3(0.0, 0.8, -2.0)
	await _until(func() -> bool: return jet.phase == FireJet.Phase.CALM)
	await _put_ball(Vector3(-0.2, 0.75, 0.0))
	await _until(func() -> bool: return burns[0] > 0)
	await _wait(5)
	_check(_ball.linear_velocity.x < -3.0 and absf(_ball.linear_velocity.z) < 0.5, "sideways it never pushes along the flame")
	jet.free()
	ground.free()


func _test_geyser() -> void:
	print("  -- geyser")
	var ground: NarrowBridge = load("res://scenes/stage_parts/narrow_bridge.tscn").instantiate()
	ground.width = 30.0
	ground.length = 10.0
	ground.position = Vector3(0.0, 0.0, 6.0)
	root.add_child(ground)
	var ledge: NarrowBridge = load("res://scenes/stage_parts/narrow_bridge.tscn").instantiate()
	ledge.width = 30.0
	ledge.length = 20.0
	ledge.position = Vector3(0.0, 6.0, -4.0)
	root.add_child(ledge)
	var geyser: Geyser = load("res://scenes/stage_parts/geyser.tscn").instantiate()
	root.add_child(geyser)
	for weight: float in [1.0, 1.24, 0.88]:  # knockback of the plain ball, Pip and Bolt
		_ball.knockback = weight
		for from: Vector3 in [Vector3(0.0, 0.75, 0.0), Vector3(0.5, 0.75, 0.3)]:
			await _until(func() -> bool: return geyser.phase == Geyser.Phase.CALM)
			await _put_ball(from)
			await _until(func() -> bool: return geyser.phase == Geyser.Phase.WARNING)
			await _wait(10)
			var is_warned: bool = _ball.linear_velocity.y < 0.5
			await _until(func() -> bool: return _ball.linear_velocity.y > 10.0)
			await _until(func() -> bool: return _ball.linear_velocity.y < 0.0)
			await _until(func() -> bool: return _ball.is_on_ground())
			var at: Vector3 = _ball.global_position
			_check(is_warned and at.y > 6.0 and absf(at.x) < 0.5 and absf(at.z + geyser.carry) < 0.8, "bubbles, then a throw onto the ledge (%.1f m ahead)" % -at.z)
	_ball.knockback = 1.0
	for air_control: float in [1.0, 1.4]:
		_ball.air_control = air_control
		await _until(func() -> bool: return geyser.phase == Geyser.Phase.ERUPTING)
		await _put_ball(Vector3(0.0, 0.75, 0.0))
		await _until(func() -> bool: return _ball.linear_velocity.y > 10.0)
		_ball.set_gravity_direction(Vector3.DOWN.rotated(Vector3.RIGHT, deg_to_rad(23.0)))
		await _until(func() -> bool: return _ball.linear_velocity.y < 0.0)
		await _until(func() -> bool: return _ball.is_on_ground())
		_ball.set_gravity_direction(Vector3.DOWN)
		var ahead: float = -_ball.global_position.z
		_check(ahead > geyser.carry + 0.5 and ahead < geyser.carry + 5.0, "tilting forward all the way only takes it to %.1f m" % ahead)
	_ball.air_control = 1.0
	geyser.free()
	ledge.free()
	ground.free()


func _test_tube() -> void:
	print("  -- lava tube")
	var tube: LavaTube = load("res://scenes/stage_parts/lava_tube.tscn").instantiate()
	root.add_child(tube)
	await _wait(3)
	var space: PhysicsDirectSpaceState3D = tube.get_world_3d().direct_space_state
	var middle := Vector3(0.0, 2.5, -tube.length * 0.5)
	var is_closed: bool = true
	for i in 24:
		var angle: float = PI * i / 23.0
		var out: Vector3 = middle + Vector3(cos(angle), sin(angle), 0.0) * 12.0
		for ends: Array in [[middle, out], [out, middle]]:
			is_closed = is_closed and not space.intersect_ray(PhysicsRayQueryParameters3D.create(ends[0], ends[1], StagePiece.STAGE_LAYER)).is_empty()
	_check(is_closed, "solid from inside and outside")
	var along := PhysicsRayQueryParameters3D.create(Vector3(0.0, 4.5, 2.0), Vector3(0.0, 4.5, -tube.length - 2.0), StagePiece.STAGE_LAYER)
	_check(space.intersect_ray(along).is_empty(), "with room for the camera all the way through")
	tube.free()


func _test_sinking() -> void:
	print("  -- sinking into lava")
	_ball.free()  # the stage has its own
	var level: Level = Stages.basic()
	var pool: LavaPool = load("res://scenes/stage_parts/lava_pool.tscn").instantiate()
	pool.size = Vector2(60.0, 60.0)
	pool.position = Vector3(200.0, 0.0, 0.0)
	level.add_child(pool)
	root.add_child(level)
	await _until(func() -> bool: return level.state == Level.State.PLAYING)
	var ball: Ball = level.ball
	for height: float in [1.5, 25.0]:
		ball.reset_to(Transform3D(Basis.IDENTITY, pool.position + Vector3.UP * height))
		await ball.teleported
		level.camera_rig.snap_to_target()
		await _until(func() -> bool: return level.state == Level.State.FALLEN)
		var seen: int = 0
		var lowest_view: float = INF
		var frames: int = 0
		while level.state == Level.State.FALLEN and ball.visible and frames < 200:
			frames += 1
			seen += int(ball.global_position.y > -ball.ball_radius)
			lowest_view = minf(lowest_view, level.camera_rig.get_view().origin.y)
			await physics_frame
		_check(seen > 40 and seen < frames, "from %.1f m up it's seen for %.1f s, then gone" % [height, seen / 60.0])
		_check(ball.global_position.y > -2.0 and lowest_view > 1.0, "with the camera above the lava (%.1f m)" % lowest_view)
		await _until(func() -> bool: return level.state == Level.State.PLAYING)
		await _wait(30)
		_check(not ball.freeze and ball.global_position.y > 0.0 and ball.global_position.x < 100.0
			and level.camera_rig.lowest_height == -INF, "and it's back in play afterwards")
	level.free()


func _put_ball(at: Vector3) -> void:
	_ball.reset_to(Transform3D(Basis.IDENTITY, at))
	await _ball.teleported


func _wait(frames: int) -> void:
	for _i in frames:
		await physics_frame


func _until(condition: Callable) -> void:
	for _i in 600:
		if condition.call():
			return
		await physics_frame


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
