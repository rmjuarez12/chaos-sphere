extends SceneTree
## Headless check for the volcano's parts: a rock sinks under the ball and
## floats back up, lava swallows the ball, and a fire jet warns before it burns.
## Run: godot --headless --path . --script res://tests/test_volcano_parts.gd

var _failures: int = 0
var _ball: Ball


func _initialize() -> void:
	await process_frame
	_ball = load("res://scenes/ball/ball.tscn").instantiate()
	_ball.position = Vector3(0.0, 0.6, 0.0)
	root.add_child(_ball)
	await _test_rock()
	await _test_jet()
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
