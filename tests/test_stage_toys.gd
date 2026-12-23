extends SceneTree
## Headless check for boost pads, launchers, crumbling tiles and half-pipes.
## Run: godot --headless --path . --script res://tests/test_stage_toys.gd

const BALL := preload("res://scenes/ball/ball.tscn")
const BOOST := preload("res://scenes/stage_parts/boost_pad.tscn")
const TILE := preload("res://scenes/stage_parts/crumbling_tile.tscn")
const PIPE := preload("res://scenes/stage_parts/half_pipe.tscn")
const FLOOR := preload("res://scenes/stage_parts/narrow_bridge.tscn")

var _failures: int = 0
var _world: Node3D
var _ball: Ball


func _initialize() -> void:
	await _test_boost()
	await _test_launcher()
	await _test_tile()
	await _test_pipe()
	for _i in 10:
		await process_frame  # let sounds finish releasing before quitting
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _test_boost() -> void:
	_new_world(Vector3(0.0, 0.75, 0.0), true)
	var pad: BoostPad = BOOST.instantiate()
	pad.position = Vector3(0.0, 0.0, -6.0)
	pad.speed = 20.0
	_world.add_child(pad)
	await _ticks(5)
	_roll(Vector3(1.0, 0.0, -8.0))
	await _until(func() -> bool: return _ball.linear_velocity.z < -15.0)
	_check(_ball.linear_velocity.z < -19.0 and _ball.linear_velocity.z > -20.5, "slow ball boosted to the pad's speed")
	_check(_ball.linear_velocity.x > 0.5, "sideways motion kept")
	_ball.reset_to(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.75, 0.0)))
	await _ball.teleported
	_roll(Vector3(0.0, 0.0, -30.0))
	await _until(func() -> bool: return _ball.global_position.z < -9.0)
	_check(_ball.linear_velocity.z < -25.0, "faster ball isn't slowed down")
	_end_world()


func _test_launcher() -> void:
	var speeds: Array[float] = [7.0, 12.0]
	var peaks: Array[float] = []
	for approach: float in speeds:
		_new_world(Vector3(0.0, 0.75, 0.0), true)
		var pad: BoostPad = BOOST.instantiate()
		pad.position = Vector3(0.0, 0.0, -4.0)
		pad.speed = 18.8
		pad.launch_angle_degrees = 70.0
		_world.add_child(pad)
		await _ticks(5)
		_roll(Vector3(0.0, 0.0, -approach))
		var peak: Array[float] = [0.0]
		await _until(func() -> bool:
			peak[0] = maxf(peak[0], _ball.global_position.y)
			return peak[0] > 2.0 and _ball.linear_velocity.y < 0.0)
		peaks.append(peak[0])
		_end_world()
	_check(peaks[0] > 6.8, "launcher clears a 5.5 m ledge (peak %.1f m)" % peaks[0])
	_check(absf(peaks[0] - peaks[1]) < 0.3, "same arc whatever the approach speed")


func _test_tile() -> void:
	_new_world(Vector3(0.0, 0.75, 0.0), false)
	var tile: CrumblingTile = TILE.instantiate()
	tile.crumble_delay = 0.5
	tile.return_delay = 1.0
	_world.add_child(tile)
	await _ticks(20)
	_check(tile.state == CrumblingTile.State.SHAKING and _ball.global_position.y > 0.6, "touched tile shakes but still holds")
	await _ticks(30)
	_check(tile.state == CrumblingTile.State.GONE and _ball.global_position.y < 0.6, "then it drops the ball")
	# Hold the ball where the tile was: it must not grow back into it.
	_ball.hold_still()
	_ball.reset_to(Transform3D(Basis.IDENTITY, Vector3(0.0, -0.2, 0.0)))
	await _ball.teleported
	for _i in 70:
		_ball.linear_velocity = Vector3.ZERO
		_ball.global_position = Vector3(0.0, -0.2, 0.0)
		await physics_frame
	_check(tile.state == CrumblingTile.State.GONE, "doesn't return while the ball is in the way")
	_ball.reset_to(Transform3D(Basis.IDENTITY, Vector3(0.0, 4.0, 0.0)))
	await _ball.teleported
	await _ticks(60)
	_check(_ball.global_position.y > 0.6, "solid again for the next landing")
	_end_world()


func _test_pipe() -> void:
	var pipe: HalfPipe = PIPE.instantiate()
	pipe.length = 18.0 * PI * 0.5
	pipe.turn_degrees = 90.0
	pipe.drop = 3.0
	var end: Transform3D = pipe.get_end_transform()
	_check(end.origin.is_equal_approx(Vector3(18.0, -3.0, -18.0)) and (-end.basis.z).is_equal_approx(Vector3.RIGHT),
		"a right turn ends to the right, facing right, lower down")
	_new_world(Vector3(0.0, 0.8, -0.5), false)
	_world.add_child(pipe)
	await _ticks(5)
	_roll(Vector3(0.0, 0.0, -16.0))
	var crashes: Array[int] = [0]
	_ball.crashed.connect(func(_p: Vector3, _n: Vector3, _s: float) -> void: crashes[0] += 1)
	var highest: Array[float] = [0.0]
	await _until(func() -> bool:
		var local: Vector3 = _ball.global_position - Vector3(18.0, 0.0, 0.0)
		highest[0] = maxf(highest[0], Vector2(local.x, local.z).length() - 18.0)
		return _ball.global_position.x > 17.0)
	_check(_ball.global_position.x > 17.0, "unsteered ball follows the bend to the end")
	_check(highest[0] > 1.5 and crashes[0] == 0, "it rides up the outside without crashing (%.1f m out)" % highest[0])
	_end_world()


func _new_world(ball_position: Vector3, with_floor: bool) -> void:
	_world = Node3D.new()
	root.add_child(_world)
	if with_floor:
		var ground: NarrowBridge = FLOOR.instantiate()
		ground.width = 20.0
		ground.length = 80.0
		ground.position.z = 5.0
		_world.add_child(ground)
	_ball = BALL.instantiate()
	_ball.position = ball_position
	_world.add_child(_ball)


func _end_world() -> void:
	_world.free()


## Sets the ball rolling, with matching spin so friction doesn't slow it down.
func _roll(velocity: Vector3) -> void:
	_ball.linear_velocity = velocity
	_ball.angular_velocity = Vector3.UP.cross(velocity) / _ball.ball_radius


func _ticks(count: int) -> void:
	for _i in count:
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
