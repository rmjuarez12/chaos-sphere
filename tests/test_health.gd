extends SceneTree
## Headless check for health: full to begin with, lost by falls, time over and
## bumpers (every hit), scythes (once per pass, pushing the ball), game over at 0, carried from stage to
## stage with some recovered, and the bar in the HUD.
## Run: godot --headless --path . --script res://tests/test_health.gd

const Stages := preload("res://tests/stage_fixtures.gd")

var _failures: int = 0
var _level: Level
var _ball: Ball
var _respawns: int = 0
var _game_overs: int = 0


func _initialize() -> void:
	await process_frame  # nothing is in the tree before the first frame
	(root.get_node("GameProgress") as PlayerProgress).clear()
	_use(Stages.basic())
	await _wait_physics(10)
	var label: Label = _level.get_node("Hud").get_node("%HealthLabel")
	var bar: HealthBar = _level.get_node("Hud").get_node("%HealthBar")
	var message: Label = _level.get_node("Hud").get_node("%MessageLabel")

	# 1. A run starts with full health.
	_check(_level.health == 100 and label.text == "100" and bar.fill == 1.0, "starts with full health (%s)" % label.text)

	# 2. A fall costs some and respawns.
	await _fall_out()
	_check(_level.health == 75 and label.text == "75" and is_equal_approx(bar.fill, 0.75), "a fall costs 25 HP (%s)" % label.text)
	_check(_level.state == Level.State.PLAYING, "and the ball respawns")

	# 3. So does running out of time.
	var before: int = _respawns
	_level.level_timer.time_limit = 0.3
	_level.level_timer.reset()
	_level.level_timer.start()
	await _wait_until(func() -> bool: return _respawns > before, 200)
	_check(_level.health == 50, "time over costs 25 HP (%d left)" % _level.health)
	_level.level_timer.time_limit = 999.0
	_level.level_timer.reset()
	_level.level_timer.start()

	# 4. Losing the last HP is game over, even if the damage is more than what's left.
	before = _respawns
	_level.health = 10
	await _drop()
	await _wait_until(func() -> bool: return _game_overs > 0, 120)
	_check(_game_overs == 1 and _level.state == Level.State.GAME_OVER and _level.health == 0, "losing the last HP is game over")
	_check(message.visible and message.text == "GAME OVER", "HUD shows GAME OVER (%s)" % message.text)
	_check(_respawns == before, "no respawn during the game over screen")
	await _wait_until(func() -> bool: return _respawns > before, 120)
	_check(_level.state == Level.State.PLAYING and _level.health == 100 and label.text == "100", "the stage restarts with full health")
	_check(not message.visible, "game over message is cleared")

	# 5. The next stage starts with what's left, plus some for the clear.
	_level.health = 40
	before = _respawns
	_ball.reset_to(Transform3D(Basis.IDENTITY, _level.get_node("Goal").global_position + Vector3.UP * _ball.ball_radius))
	await _ball.teleported
	await _wait_until(func() -> bool: return _respawns > before, 300)
	_check(_level.health == 65, "clearing gives 25 HP back (%d)" % _level.health)
	_level.free()
	_use(Stages.basic())
	label = _level.get_node("Hud").get_node("%HealthLabel")
	_check(_level.health == 65 and label.text == "65", "carried to the next stage (%s)" % label.text)
	_check(label.get_theme_color("font_color") == Color.WHITE, "shown as normal, not as a loss")
	_check(_level._heal(1000) == 35 and _level.health == 100, "never above the maximum")
	await _wait_physics(5)
	_level.free()

	await _test_bumpers()
	await _test_scythe()
	for _i in 10:
		await process_frame  # let sounds finish releasing before quitting
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _test_bumpers() -> void:
	(root.get_node("GameProgress") as PlayerProgress).clear()
	_use(Stages.stage_parts())
	await _wait_physics(10)
	var bumper: Bumper = _level.get_node("Stage/Bumper1")
	var kicks: Array[int] = [0]
	bumper.bumped.connect(func(_b: Ball) -> void: kicks[0] += 1)

	# 6. Every hit costs a little, also in quick succession.
	await _hit(bumper)
	_check(kicks[0] == 1 and _level.health == 95, "a bumper costs 5 HP (%d)" % _level.health)
	await _hit(bumper)
	_check(kicks[0] == 2 and _level.health == 90, "and so does another hit right away (%d)" % _level.health)

	# 7. A bumper can take the last HP: game over on the spot, and no more kicks.
	_level.health = 5
	var before: int = _respawns
	_game_overs = 0
	await _hit(bumper)
	_check(_game_overs == 1 and _level.state == Level.State.GAME_OVER and _level.health == 0, "the last HP lost to a bumper is game over")
	_check(not _level.level_timer.is_running, "the clock stops")
	var kicks_so_far: int = kicks[0]
	var held_at: Vector3 = _ball.global_position
	await _wait_physics(12)
	_check(kicks[0] == kicks_so_far and _ball.global_position.is_equal_approx(held_at), "the ball stays there, without being kicked")
	await _wait_until(func() -> bool: return _respawns > before, 200)
	_check(_level.health == 100 and _level.state == Level.State.PLAYING, "then the stage restarts")
	_level.free()


func _test_scythe() -> void:
	for spin: float in [90.0, -90.0]:
		(root.get_node("GameProgress") as PlayerProgress).clear()
		var level: Level = Stages.basic()
		var sweeper: RotatingPlatform = load("res://scenes/platforms/sweeper.tscn").instantiate()
		sweeper.degrees_per_second = spin
		# On a floor of its own, with room to be pushed around.
		Stages._box(level, "ScytheFloor", Vector3(80.0, 1.0, 80.0), Vector3(100.0, -0.5, 0.0))
		sweeper.position = Vector3(100.0, 0.0, 0.0)
		level.add_child(sweeper)
		_use(level)
		await _wait_until(func() -> bool: return _level.state == Level.State.PLAYING, 200)
		var cuts: Array[int] = [0]
		var sound: AudioStreamPlayer3D = sweeper.get_node("Blades/CutSound")
		(sweeper.get_node("Blades") as ScytheBlades).cut.connect(func(_b: Ball) -> void: cuts[0] += 1)

		# 8. One pass is one cut, and it pushes the ball ahead of the blade.
		sweeper.elapsed = 0.0
		_ball.reset_to(Transform3D(Basis.IDENTITY, sweeper.global_position + Vector3(0.0, _ball.ball_radius, 4.0)))
		await _ball.teleported
		await _wait_until(func() -> bool: return cuts[0] > 0, 200)
		_check(sound.playing and sound.global_position.distance_to(_ball.global_position) < 0.5, "the cut is heard where the ball is")
		await _wait_physics(2)
		var push: float = _ball.linear_velocity.x * signf(spin)
		var blade_speed: float = deg_to_rad(90.0) * 4.0
		_check(push > blade_speed and push < blade_speed + 4.0, "a scythe pushes the ball off a little faster than the blade (%.1f m/s)" % push)
		await _wait_physics(45)
		_check(cuts[0] == 1 and _level.health == 90, "one pass costs 10 HP once (%d cut(s), %d HP)" % [cuts[0], _level.health])

		# 9. It never sweeps through the ball, near the post or out at the tip.
		var blades: ScytheBlades = sweeper.get_node("Blades")
		for distance: float in [2.5, 4.0, 5.5, 6.8]:
			_check(await _stays_on_side(sweeper, blades, distance, 0.0), "the blade doesn't pass through the ball %.1f m out" % distance)
			_check(await _stays_on_side(sweeper, blades, distance, -signf(spin) * 9.0), "nor when it rolls into the blade")
			if distance < 5.0:  # farther out the ball flies past the tip
				_check(await _stays_on_side(sweeper, blades, distance, signf(spin) * 24.0), "nor when it catches up from behind")
		_level.free()


## Puts the ball in a blade's way, or behind the blade if it moves along with it,
## and watches that it stays on that side of the blade while they touch.
func _stays_on_side(sweeper: RotatingPlatform, blades: ScytheBlades, distance: float, speed: float) -> bool:
	var spin: float = signf(sweeper.degrees_per_second)
	var is_behind: bool = speed * spin > 0.0
	_level.health = 100
	# Out of reach until the last pass is over.
	_ball.reset_to(Transform3D(Basis.IDENTITY, sweeper.global_position + Vector3(0.0, _ball.ball_radius, 20.0)))
	await _wait_physics(65)
	# At 1 s a blade points at +Z, where the ball is, and moves toward spin * X.
	sweeper.elapsed = 0.85 if is_behind else 0.3
	var start := Vector3(-2.5 * spin if is_behind else 0.0, _ball.ball_radius, distance)
	_ball.reset_to(Transform3D(Basis.IDENTITY, sweeper.global_position + start))
	await _ball.teleported
	_ball.linear_velocity = Vector3(speed, 0.0, 0.0)
	_ball.angular_velocity = Vector3(0.0, 0.0, -speed / _ball.ball_radius)
	var touched: bool = false
	for _i in 60:
		await physics_frame
		if not blades.overlaps_body(_ball):
			continue
		touched = true
		if blades.is_ahead(_ball.global_position) == is_behind:
			return false
	return touched


func _use(level: Level) -> void:
	_level = level
	_level.fall_respawn_delay = 0.2
	_level.time_over_delay = 0.2
	_level.game_over_delay = 0.5
	_level.goal_sequence.orbit_duration = 0.3
	_level.goal_sequence.float_duration = 0.2
	_level.ball_respawned.connect(func() -> void: _respawns += 1)
	_level.game_over.connect(func() -> void: _game_overs += 1)
	root.add_child(_level)
	_ball = _level.ball


func _hit(bumper: Bumper) -> void:
	_ball.reset_to(Transform3D(Basis.IDENTITY, bumper.global_position + Vector3(0.0, _ball.ball_radius, bumper.radius + _ball.ball_radius + 0.02)))
	await _ball.teleported
	await _wait_physics(12)


func _drop() -> void:
	_ball.reset_to(Transform3D(Basis.IDENTITY, Vector3(0.0, -14.0, 0.0)))
	await _ball.teleported


func _fall_out() -> void:
	var before: int = _respawns
	await _drop()
	await _wait_until(func() -> bool: return _respawns > before, 120)
	await _wait_physics(3)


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
