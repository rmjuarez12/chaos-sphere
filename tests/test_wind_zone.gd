extends SceneTree
## Headless check for WindZone: gusts warn before they blow and push light
## characters further, and an updraft lifts the ball to the floor above.
## Run: godot --headless --path . --script res://tests/test_wind_zone.gd

var _failures: int = 0
var _ball: Ball


func _initialize() -> void:
	await process_frame
	var ground: NarrowBridge = load("res://scenes/stage_parts/narrow_bridge.tscn").instantiate()
	ground.width = 60.0
	ground.length = 60.0
	ground.position = Vector3(0.0, 0.0, 30.0)
	ground.floor_surface = load("res://resources/surfaces/ice.tres")
	root.add_child(ground)
	_ball = load("res://scenes/ball/ball.tscn").instantiate()
	_ball.position = Vector3(0.0, 0.6, 0.0)
	root.add_child(_ball)
	await _test_rhythm()
	await _test_updraft()
	for _i in 60:
		await process_frame  # let sounds finish releasing before quitting
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _test_rhythm() -> void:
	var gust: WindZone = load("res://scenes/stage_parts/gust.tscn").instantiate()
	gust.size = Vector3(6.0, 4.0, 6.0)
	gust.rotation.y = -PI * 0.5  # blows toward +X
	var gusts: Array[int] = [0]
	gust.gust_started.connect(func() -> void: gusts[0] += 1)
	root.add_child(gust)
	var frames: Dictionary[int, int] = {}
	var order: Array[int] = []
	var moved_early: bool = false
	for _i in roundi((gust.calm_time + gust.warning_time) * 60.0) - 2:
		await physics_frame
		frames[gust.phase] = frames.get(gust.phase, 0) + 1
		if not order.has(gust.phase):
			order.append(gust.phase)
		moved_early = moved_early or absf(_ball.global_position.x) > 0.05
	_check(order == [WindZone.Phase.CALM, WindZone.Phase.WARNING] and not moved_early, "calm and the warning don't push")
	_check(absf(frames[WindZone.Phase.WARNING] / 60.0 - gust.warning_time) < 0.1, "the warning takes %.2f s" % (frames[WindZone.Phase.WARNING] / 60.0))
	var pushed: Array[float] = []
	for weight: float in [1.0, 1.24, 0.88]:  # knockback of the plain ball, Pip and Bolt
		_ball.knockback = weight
		await _wait_until(func() -> bool: return gust.phase == WindZone.Phase.WARNING)
		await _put_ball(Vector3(0.0, 0.52, 0.0))
		await _wait_until(func() -> bool: return gust.phase == WindZone.Phase.BLOWING)
		for _i in 40:
			await physics_frame
		pushed.append(_ball.global_position.x)
	_check(gusts[0] >= 3 and pushed[0] > 0.7 and absf(_ball.global_position.z) < 0.1, "a gust pushes along the wind (%.1f m)" % pushed[0])
	_check(pushed[1] > pushed[0] and pushed[2] < pushed[0], "a light ball further, a heavy one less %s" % [pushed])
	_ball.knockback = 1.0
	await _put_ball(Vector3(0.0, 0.52, 8.0))
	await _wait_until(func() -> bool: return gust.phase == WindZone.Phase.WARNING)
	await _wait_until(func() -> bool: return gust.phase == WindZone.Phase.CALM)
	_check(absf(_ball.global_position.x) < 0.1, "nothing outside of it")
	gust.free()


func _test_updraft() -> void:
	var updraft: WindZone = load("res://scenes/stage_parts/updraft.tscn").instantiate()
	updraft.size = Vector3(4.0, 6.0, 4.0)
	root.add_child(updraft)
	_check(updraft.is_steady() and updraft.phase == WindZone.Phase.BLOWING, "an updraft blows all the time")
	for weight: float in [1.0, 1.24, 0.88]:
		_ball.knockback = weight
		await _put_ball(Vector3(0.0, 0.52, 0.0))
		var highest: float = 0.0
		var fastest: float = 0.0
		for _i in 120:
			await physics_frame
			highest = maxf(highest, _ball.global_position.y)
			fastest = maxf(fastest, _ball.linear_velocity.y)
		_check(highest > 6.5 and highest < 9.0 and fastest <= updraft.max_speed + 0.5, "lifts the ball to %.1f m, at %.1f m/s at most" % [highest, fastest])
	await _put_ball(Vector3(0.0, 12.0, 0.0))
	var hardest: Array[float] = [0.0]
	_ball.impacted.connect(func(_at: Vector3, _normal: Vector3, strength: float) -> void: hardest[0] = maxf(hardest[0], strength))
	for _i in 240:
		await physics_frame
	_check(hardest[0] < 12.0, "and softens a fall into it (hits the floor at %.1f m/s)" % hardest[0])
	updraft.free()


func _put_ball(at: Vector3) -> void:
	_ball.reset_to(Transform3D(Basis.IDENTITY, at))
	await _ball.teleported


func _wait_until(condition: Callable) -> void:
	for _i in 600:
		if condition.call():
			return
		await physics_frame


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
