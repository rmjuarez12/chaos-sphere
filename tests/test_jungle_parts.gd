extends SceneTree
## Headless check for the jungle's parts: a mushroom throws the ball to the same
## spot from anywhere on its cap, up or down, and only from above. A leaf holds
## the ball next to the trunk, tips off whoever stays near its tip, and springs
## back. A hollow log leads the
## ball back to its middle.
## A plant snaps shut on a rhythm: it only bites whoever is on it then.
## Run: godot --headless --path . --script res://tests/test_jungle_parts.gd

var _failures: int = 0
var _ball: Ball


func _initialize() -> void:
	await process_frame
	_ball = load("res://scenes/ball/ball.tscn").instantiate()
	_ball.position = Vector3(0.0, 0.0, 8.0)
	root.add_child(_ball)
	await _test_mushroom()
	await _test_leaf()
	await _test_log()
	await _test_plant()
	await _test_swinging_log()
	await _test_boulder_run()
	for _i in 60:
		await process_frame  # let sounds finish releasing before quitting
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _test_mushroom() -> void:
	print("  -- mushroom")
	var ground: NarrowBridge = _add_floor(Vector3(0.0, -0.7, 10.0), 14.0)
	var ledge: NarrowBridge = _add_floor(Vector3(0.0, 5.0, -5.0), 20.0)
	var mushroom: Mushroom = load("res://scenes/stage_parts/mushroom.tscn").instantiate()
	root.add_child(mushroom)
	var bounces: Array[int] = [0]
	mushroom.bounced.connect(func(_b: Ball) -> void: bounces[0] += 1)
	# Rolling into it from three sides, and falling onto it.
	for way: Array in [[Vector3(0, 0.1, 4), Vector3(0, 0, -6)], [Vector3(4, 0.1, 0), Vector3(-6, 0, 0)],
			[Vector3(0, 0.1, 4), Vector3(0, 0, -13)], [Vector3(0.6, 6, 0.4), Vector3.ZERO]]:
		bounces[0] = 0
		await _put_ball(way[0])
		_ball.linear_velocity = way[1]
		await _until(func() -> bool: return bounces[0] > 0)
		await _until(func() -> bool: return _ball.linear_velocity.y < 0.0)
		await _until(func() -> bool: return _ball.is_on_ground())
		var off: float = ((_ball.global_position - mushroom.get_landing()) * Vector3(1, 0, 1)).length()
		_check(bounces[0] == 1 and _ball.global_position.y > 5.0 and off < 0.7, "one throw onto the ledge (%.1f m off)" % off)
	for air_control: float in [1.0, 1.4]:
		_ball.air_control = air_control
		await _put_ball(Vector3(0.0, 1.5, 0.0))
		await _until(func() -> bool: return _ball.linear_velocity.y > 5.0)
		_ball.set_gravity_direction(Vector3.DOWN.rotated(Vector3.RIGHT, deg_to_rad(23.0)))
		await _until(func() -> bool: return _ball.linear_velocity.y < 0.0)
		await _until(func() -> bool: return _ball.is_on_ground())
		_ball.set_gravity_direction(Vector3.DOWN)
		var ahead: float = -_ball.global_position.z
		_check(ahead > mushroom.carry + 0.5 and ahead < mushroom.carry + 5.0, "tilting forward all the way only takes it to %.1f m" % ahead)
	_ball.air_control = 1.0
	mushroom.height = 6.0
	mushroom.position.y = 5.3
	mushroom.rise = -6.0
	await _wait(3)
	await _put_ball(Vector3(0.0, 7.0, 0.0))
	await _until(func() -> bool: return _ball.linear_velocity.y > 5.0)
	ledge.position.y = -0.7
	await _until(func() -> bool: return _ball.linear_velocity.y < 0.0)
	await _until(func() -> bool: return _ball.is_on_ground())
	_check(absf(-_ball.global_position.z - mushroom.carry) < 0.8, "one can also throw it down (%.1f m ahead)" % -_ball.global_position.z)
	bounces[0] = 0
	await _put_ball(Vector3(1.4, 3.0, 0.0))
	_ball.linear_velocity = Vector3(0.0, 12.0, 0.0)
	await _wait(40)
	_check(bounces[0] == 0 and _ball.global_position.y < 5.0, "from below the cap is only in the way")
	for node: Node in [mushroom, ground, ledge]:
		node.free()


func _test_leaf() -> void:
	print("  -- drooping leaf")
	var leaf: DroopingLeaf = load("res://scenes/platforms/drooping_leaf.tscn").instantiate()
	root.add_child(leaf)
	await _put_ball(Vector3(0.0, 0.8, -leaf.length * 0.35))
	await _wait(180)
	_check(leaf.droop < 1.0 and _ball.global_position.y > 0.5, "holds the ball next to the trunk")
	await _put_ball(Vector3(0.0, 0.8, -leaf.length * 0.72))
	await _wait(30)
	var early: float = leaf.droop
	_check(early > 3.0 and early < 20.0, "gives way slowly at first near the tip (%.0f° in half a second)" % early)
	var time: float = 0.5
	while _ball.global_position.y > -6.0 and time < 10.0:
		await physics_frame
		time += 1.0 / 60.0
	_check(time < 3.0 and _ball.global_position.z < -leaf.length * 0.9, "and tips it off after %.1f s" % time)
	await _wait(90)
	_check(is_equal_approx(leaf.droop, -leaf.rest_degrees), "then springs back up")
	# Out to where a coin near the tip is within reach, and back.
	await _put_ball(Vector3(0.0, 0.8, -leaf.length * 0.4))
	_ball.set_gravity_direction(Vector3.DOWN.rotated(Vector3.RIGHT, deg_to_rad(8.0)))
	await _until(func() -> bool: return _ball.global_position.z < -leaf.length * 0.6)
	_ball.set_gravity_direction(Vector3.DOWN.rotated(Vector3.RIGHT, -deg_to_rad(23.0)))
	await _until(func() -> bool: return _ball.global_position.z > -leaf.length * 0.45 or _ball.global_position.y < -6.0)
	_check(_ball.global_position.y > -1.5, "a quick trip to the tip and back works")
	_ball.set_gravity_direction(Vector3.DOWN)
	leaf.free()


func _test_log() -> void:
	print("  -- hollow log")
	var trunk: HollowLog = load("res://scenes/stage_parts/hollow_log.tscn").instantiate()
	root.add_child(trunk)
	await _put_ball(Vector3(1.6, 1.3, -1.5))
	_ball.linear_velocity = Vector3(0.0, 0.0, -7.0)
	_ball.set_gravity_direction(Vector3.DOWN.rotated(Vector3.RIGHT, deg_to_rad(12.0)))
	var widest: float = 0.0
	for _i in 240:
		widest = maxf(widest, absf(_ball.global_position.x))
		if _ball.global_position.z < -19.0:
			break
		await physics_frame
	_check(_ball.global_position.z < -19.0 and _ball.global_position.y > 0.7 and _ball.linear_velocity.z < -7.0, "the ball rolls through without a bump")
	_check(widest < 1.7, "and its round floor keeps it in (%.1f m aside)" % widest)
	await _put_ball(Vector3(0.0, 0.76, -10.0))
	_ball.set_gravity_direction(Vector3.DOWN.rotated(Vector3.BACK, deg_to_rad(23.0)))
	await _wait(300)
	_check(_ball.global_position.y < 3.0 and absf(_ball.global_position.x) < 3.0, "even with a full tilt to the side")
	trunk.free()


func _test_plant() -> void:
	print("  -- snapping plant")
	var ground: NarrowBridge = _add_floor(Vector3(0.0, 0.0, 15.0), 30.0)
	var plant: SnappingPlant = load("res://scenes/stage_parts/snapping_plant.tscn").instantiate()
	root.add_child(plant)
	var bites: Array[int] = [0]
	plant.bitten.connect(func(_b: Ball) -> void: bites[0] += 1)
	await _put_ball(Vector3(0.0, 0.76, 4.0))
	for start: Vector2 in [Vector2(0.0, 3.0), Vector2(0.6, 3.0), Vector2(1.0, 5.0)]:
		await _until(func() -> bool: return plant.phase == SnappingPlant.Phase.SHUT)
		await _until(func() -> bool: return plant.phase == SnappingPlant.Phase.OPEN and plant._jaw_degrees < 10.0)
		await _put_ball(Vector3(start.x, 0.76, 4.0))
		_ball.linear_velocity = Vector3(0.0, 0.0, -start.y)
		_ball.set_gravity_direction(Vector3.DOWN.rotated(Vector3.RIGHT, deg_to_rad(20.0)))
		var highest: float = 0.0
		var frames: int = 0
		while _ball.global_position.z > -2.5 and frames < 150:
			highest = maxf(highest, _ball.global_position.y)
			frames += 1
			await physics_frame
		_check(bites[0] == 0 and frames < 110 and highest < 1.5, "open, the ball rolls through from %.1f m aside (%.1f s, up to %.2f)" % [start.x, frames / 60.0, highest])
	await _until(func() -> bool: return plant.phase == SnappingPlant.Phase.SHUT)
	await _until(func() -> bool: return plant.phase == SnappingPlant.Phase.OPEN and plant._jaw_degrees < 10.0)
	await _put_ball(Vector3(4.0, 0.76, 0.0))
	_ball.linear_velocity = Vector3(-6.0, 0.0, 0.0)
	await _wait(50)
	_check(_ball.global_position.x > 2.3, "but its raised sides are solid (stopped at %.1f m)" % _ball.global_position.x)
	await _until(func() -> bool: return plant.phase == SnappingPlant.Phase.SHUT)
	await _until(func() -> bool: return plant.phase == SnappingPlant.Phase.OPEN)
	await _put_ball(Vector3(0.2, 0.76, 0.5))
	await _until(func() -> bool: return plant.phase == SnappingPlant.Phase.WARNING)
	var warned: int = 0
	while plant.phase == SnappingPlant.Phase.WARNING:
		warned += 1
		await physics_frame
	_check(bites[0] <= 1 and absf(warned / 60.0 - plant.warning_time) < 0.1, "trembles for %.2f s first" % (warned / 60.0))
	var top: float = 0.0
	for _i in 70:
		top = maxf(top, _ball.global_position.y)
		await physics_frame
	_check(top > 2.5, "then pops the ball up (%.1f m high)" % top)
	_check(bites[0] == 1 and _ball.global_position.z > 2.9, "biting once, and it lands clear of the plant (%d, %s)" % [bites[0], _ball.global_position])
	await _until(func() -> bool: return plant.phase == SnappingPlant.Phase.OPEN)
	await _until(func() -> bool: return plant.phase == SnappingPlant.Phase.SHUT)
	await _put_ball(Vector3(0.0, 0.76, 4.0))
	_ball.linear_velocity = Vector3(0.0, 0.0, -7.0)
	await _wait(40)
	_check(bites[0] == 1 and _ball.global_position.z > 1.0, "shut, it's solid but harmless (%d, %s)" % [bites[0], _ball.global_position])
	plant.free()
	ground.free()


func _test_swinging_log() -> void:
	print("  -- swinging log")
	var ground: NarrowBridge = _add_floor(Vector3(0.0, 0.0, 15.0), 30.0)
	var swinging: SwingingLog = load("res://scenes/stage_parts/swinging_log.tscn").instantiate()
	root.add_child(swinging)
	await _put_ball(Vector3(0.0, 0.76, 6.0))
	var widest: float = 0.0
	for _i in 220:
		widest = maxf(widest, absf(swinging.get_offset()))
		await physics_frame
	_check(widest > 2.8 and widest < 4.0, "swings %.1f m to each side" % widest)
	var expected: float = swinging.get_offset(0.5)
	await _wait(30)
	_check(absf(swinging.get_offset() - expected) < 0.15, "in a steady rhythm")
	await _until(func() -> bool: return swinging.get_offset() > 2.5)
	await _put_ball(Vector3(0.0, 0.76, 0.0))
	var fastest: float = 0.0
	var highest: float = 0.0
	for _i in 80:
		fastest = minf(fastest, _ball.linear_velocity.x)
		highest = maxf(highest, _ball.global_position.y)
		await physics_frame
	_check(fastest < -5.0 and fastest > -16.0 and highest < 2.5, "knocks the ball aside at %.1f m/s (up to %.1f m high)" % [-fastest, highest])
	await _until(func() -> bool: return swinging.get_offset() > 0.0 and swinging.get_offset(0.1) > swinging.get_offset())
	await _put_ball(Vector3(-1.6, 0.76, 3.0))
	_ball.linear_velocity = Vector3(0.0, 0.0, -11.0)
	await _wait(55)
	_check(absf(_ball.global_position.x + 1.6) < 0.3 and _ball.global_position.z < -1.8, "and there's room on the side it has left (%s)" % _ball.global_position)
	swinging.free()
	ground.free()


func _test_boulder_run() -> void:
	print("  -- boulder run")
	var ground: NarrowBridge = _add_floor(Vector3(0.0, 0.0, 30.0), 60.0)
	var boulders: BoulderRun = load("res://scenes/stage_parts/boulder_run.tscn").instantiate()
	boulders.position.z = 28.0
	boulders.top_length = 20.0
	boulders.ramp_length = 10.0
	boulders.ramp_degrees = 0.0
	boulders.foot_length = 20.0
	root.add_child(boulders)
	var hits: Array[int] = [0]
	boulders.struck.connect(func(_b: Ball) -> void: hits[0] += 1)
	await _put_ball(Vector3(0.0, 0.76, 0.0))
	await _until(func() -> bool: return hits[0] > 0)
	_check(boulders.get_time_to_pass(28.0) < 0.6, "hits whoever is in front, when it said it would")
	var highest: float = 0.0
	_ball.set_gravity_direction(Vector3(0.4, -1.0, 0.0))  # steering against it
	for _i in 100:
		highest = maxf(highest, _ball.global_position.y)
		await physics_frame
	_ball.set_gravity_direction(Vector3.DOWN)
	_check(hits[0] == 1 and highest > 4.4, "once, and tosses the ball high over the rails (%d, %.1f m high)" % [hits[0], highest])
	_check(_ball.global_position.x < -18.0, "and far to its left, whatever the player does (%s)" % _ball.global_position)
	await _until(func() -> bool: return boulders._tossed == null)
	await _put_ball(Vector3(3.2, 0.76, 0.0))
	for _i in 400:
		await physics_frame
	_check(hits[0] == 1, "and rolls past whoever is next to it")
	boulders.free()
	ground.free()


func _add_floor(at: Vector3, length: float) -> NarrowBridge:
	var piece: NarrowBridge = load("res://scenes/stage_parts/narrow_bridge.tscn").instantiate()
	piece.width = 30.0
	piece.length = length
	piece.position = at
	root.add_child(piece)
	return piece


func _put_ball(at: Vector3) -> void:
	_ball.set_gravity_direction(Vector3.DOWN)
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
