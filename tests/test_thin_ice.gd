extends SceneTree
## Headless check for ThinIce: it cracks in steps while the ball is on it,
## breaks after hold_time in all, and freezes over again.
## Run: godot --headless --path . --script res://tests/test_thin_ice.gd

var _failures: int = 0
var _ice: ThinIce
var _ball: Ball


func _initialize() -> void:
	await process_frame
	_ice = load("res://scenes/stage_parts/thin_ice.tscn").instantiate()
	root.add_child(_ice)
	_ball = load("res://scenes/ball/ball.tscn").instantiate()
	_ball.position = Vector3(6.0, 0.8, 0.0)
	root.add_child(_ball)
	var ground: NarrowBridge = load("res://scenes/stage_parts/narrow_bridge.tscn").instantiate()
	ground.width = 20.0
	ground.length = 20.0
	ground.position = Vector3(0.0, -4.0, 10.0)
	root.add_child(ground)
	var times_broken: Array[int] = [0]
	_ice.broken.connect(func() -> void: times_broken[0] += 1)

	await _put_ball(Vector3(6.0, 0.8, 0.0))
	_check(_ice.get_crack_step() == 0 and not _ice.is_broken, "whole until the ball is on it")
	await _put_ball(Vector3(0.0, 0.8, 0.0))
	var steps: Array[int] = []
	var frames: int = 0
	while not _ice.is_broken and frames < 300:
		await physics_frame
		frames += 1
		if not _ice.is_broken and not steps.has(_ice.get_crack_step()):
			steps.append(_ice.get_crack_step())
		if frames == 45:
			_check(_ball.global_position.y > 0.6, "carries the ball meanwhile")
	_check(steps.slice(-3) == [1, 2, 3], "cracks in three steps %s" % [steps])
	_check(absf(frames / 60.0 - _ice.hold_time) < 0.15, "breaks after %.2f s" % (frames / 60.0))
	await _wait(60)
	_check(_ball.global_position.y < -2.0 and times_broken[0] == 1, "the ball falls through")
	await _wait(150)
	_check(not _ice.is_broken and _ice.get_crack_step() == 0, "freezes over again, whole")

	await _put_ball(Vector3(0.0, 0.8, 0.0))
	await _wait(50)
	var step: int = _ice.get_crack_step()
	await _put_ball(Vector3(6.0, 0.8, 0.0))
	await _wait(120)
	_check(step > 0 and _ice.get_crack_step() == step and not _ice.is_broken, "getting off stops the cracking, but doesn't mend it")

	await _put_ball(Vector3(0.0, 0.8, 0.0))
	await _wait(75)
	_check(_ice.is_broken, "the rest of the time runs out")
	_ball.freeze = true
	_ball.global_position = Vector3(0.0, 0.2, 0.0)
	await _wait(240)
	_check(_ice.is_broken, "doesn't freeze over around the ball")
	_ball.free()
	await _wait(10)
	_check(not _ice.is_broken, "but once it's gone")

	for _i in 60:
		await process_frame  # let sounds finish releasing before quitting
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _put_ball(at: Vector3) -> void:
	_ball.reset_to(Transform3D(Basis.IDENTITY, at))
	await _ball.teleported


func _wait(frames: int) -> void:
	for _i in frames:
		await physics_frame


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
