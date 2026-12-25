extends SceneTree
## Headless check for the jungle's parts: a mushroom throws the ball to the same
## spot from anywhere on its cap, up or down, and only from above. A leaf holds
## the ball next to the trunk, tips off whoever stays near its tip, and springs
## back.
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
