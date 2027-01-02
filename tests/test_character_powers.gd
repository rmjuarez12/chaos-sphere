extends SceneTree
## Headless check for the characters' powers: Pip's wind lifts without being
## a jump, Bolt's charge launches the ball and breaks its fall.
## Run: godot --headless --path . --script res://tests/test_character_powers.gd

const Stages := preload("res://tests/stage_fixtures.gd")

var _failures: int = 0
var _level: Level
var _ball: Ball
var _power: CharacterPower


func _initialize() -> void:
	await process_frame  # nothing is in the tree before the first frame
	await _test_wind()
	await _test_charge()
	await _test_checkpoints()
	await _start("")
	_check(_power == null and not _level.get_node("Hud/%Power").visible, "the capsule has no power")
	_level.free()
	(root.get_node("GameProgress") as PlayerProgress).clear()
	for _i in 10:
		await process_frame  # let sounds finish releasing before quitting
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _test_wind() -> void:
	print("  -- wind")
	await _start("pip")
	_check(_power is WindPower, "Pip has the wind")
	_check(not _power.is_shielded(), "which is no shield")
	await _steps(5)
	_check(_level.get_node("Hud/%Power").visible, "shown in the HUD")

	var ground: float = _ball.global_position.y
	_press(true)
	await _steps(4)
	_check(_ball.linear_velocity.y > 0.0 and _ball.linear_velocity.y < 2.0, "lifts gently, no jump (%.1f m/s)" % _ball.linear_velocity.y)
	var top: float = ground
	var fastest: float = 0.0
	for _i in 120:
		await physics_frame
		top = maxf(top, _ball.global_position.y)
		fastest = maxf(fastest, _ball.linear_velocity.y)
	print("       rises %.1f m from the floor" % (top - ground))
	_check(top - ground > 2.0 and fastest <= (_power as WindPower).max_rise_speed, "rises steadily (%.1f m/s)" % fastest)
	_check(not _power.is_active, "runs out")
	_press(false)

	# Falling: compare the same fall with and without the wind.
	await _drop(20.0, -12.0)
	_power.energy = 0.0
	await _steps(5)
	_check(_power.energy == 0.0, "doesn't refill in the air")
	await _drop(20.0, -12.0)
	_press(true)
	await _steps(10)
	_check(_ball.linear_velocity.y < -6.0, "a fast fall goes on at first (%.1f m/s)" % _ball.linear_velocity.y)
	var turned_after: int = 10
	while _ball.linear_velocity.y < 0.0 and turned_after < 200:
		await physics_frame
		turned_after += 1
	_check(turned_after < 60, "then turns into rising (after %.2f s)" % (turned_after / 60.0))
	_press(false)
	await _steps(3)
	_check(not _power.is_active, "stops on letting go")
	_check((_power.get_node("Sound") as AudioStreamPlayer).playing, "but its sound plays on")
	var energy: float = _power.energy
	var rested: int = 0
	for _i in 600:
		rested += int(_ball.is_on_ground())
		await physics_frame
		if _power.energy != energy:
			break
	var delay: float = (_power as WindPower).refill_delay
	_check(energy < 0.7 and _power.energy > energy and absf(rested / 60.0 - delay) < 0.1, "starts to refill after %.1f s on the ground" % (rested / 60.0))
	await _steps(150)
	await _test_wind_limits()
	_level.state = Level.State.INTRO
	_press(true)
	await _steps(2)
	_check(not _power.is_active, "not during the intro")
	_press(false)
	_level.free()


## Again and again in the air, but only with a full charge from the ground.
func _test_wind_limits() -> void:
	await _drop(20.0, 0.0)
	var casts: int = 0
	for _i in 10:
		_press(true)
		await _steps(12)
		casts += int(_power.is_active)
		_press(false)
		await _steps(3)
	_check(casts >= 4 and _power.energy == 0.0, "used again in the air until it's empty (%d times)" % casts)
	_check(not _power.can_use(), "and no more after that")

	await _drop(1.5, -2.0)
	_power.energy = 0.05
	_check(_power.can_use(), "the last bit of it works in the air")
	_press(true)
	await _steps(2)
	_press(false)
	_power.energy = 0.6
	await _until_grounded()
	await _steps(2)
	_check(_power.energy < 0.8 and not _power.can_use(), "not after landing (%d%% left)" % roundi(_power.energy * 100.0))
	_press(true)
	await _steps(5)
	_check(not _power.is_active, "pressing it does nothing")
	_press(false)
	var steps: int = 0
	while _power.energy < 1.0 and steps < 400:
		if steps % 30 == 0:
			_check(not _power.can_use(), "not yet at %d%%" % roundi(_power.energy * 100.0))
		await physics_frame
		steps += 1
	await _steps(1)
	_check(_power.can_use() and steps > 120, "ready once it's full (after %.1f s)" % (steps / 60.0))

	# A tap costs next to nothing, but as much of a wait.
	_press(true)
	await _steps(3)
	_press(false)
	await _steps(20)
	await _until_grounded()
	_check(_power.energy > 0.9 and not _power.can_use(), "a tap has to recharge too")
	await _steps(80)
	_check(not _power.can_use(), "and can't be spammed")
	await _steps(60)
	_check(_power.can_use(), "ready again after the wait")

	# Held while touching down.
	await _drop(3.0, -14.0)
	_press(true)
	await _until_grounded()
	await _steps(2)
	_check(not _power.is_active and not _power.can_use(), "landing ends it, even when held")
	_press(false)
	await _steps(230)


func _until_grounded() -> void:
	for _i in 200:
		if _ball.is_on_ground():
			return
		await physics_frame


func _test_charge() -> void:
	print("  -- charge")
	await _start("bolt")
	_check(_power is ChargePower, "Bolt has the charge")
	var charge := _power as ChargePower
	var character: BallCharacter = _ball.get_node("Character")
	var facing: Vector3 = character.get_facing()
	_press(true)
	await _steps(3)
	_check(_ball.linear_velocity.dot(facing) > charge.launch_speed * 0.9, "launches where he faces (%.1f m/s)" % _ball.linear_velocity.length())
	_check(not character.is_rolling(), "in control of it")
	_check(CharacterHandling.shrugs_off(_ball, _ball.global_position), "nothing thrown can hurt him")
	_press(false)
	await _until_over()
	_check(_ball.linear_velocity.length() < 0.5, "stops dead afterwards (%.1f m/s)" % _ball.linear_velocity.length())
	_press(true)
	await _steps(2)
	_press(false)
	_check(_ball.linear_velocity.length() < 1.0, "not again right away")
	await _steps(10)
	_check(not CharacterHandling.shrugs_off(_ball, _ball.global_position), "and he can be hurt again")
	var waited: int = 0
	while not _power.can_use() and waited < 600:
		await physics_frame
		waited += 1
	_check(waited / 60.0 > 2.5 and waited / 60.0 < charge.recharge_duration, "it takes a while to recharge (%.1f s more)" % (waited / 60.0))

	await _drop(20.0, -15.0)
	_press(true)
	await _steps(2)
	_press(false)
	_check(_ball.linear_velocity.y > -4.0, "takes most of the falling speed away (%.1f m/s)" % _ball.linear_velocity.y)
	_check(Vector2(_ball.linear_velocity.x, _ball.linear_velocity.z).length() > charge.launch_speed * 0.9, "and launches in the air too")
	await _until_over()
	_check(_ball.linear_velocity.length() < 1.5 and not _ball.is_on_ground(), "stops in the air as well (%.1f m/s)" % _ball.linear_velocity.length())

	# Something else takes over during the charge.
	for take_over: Callable in [_ball.take_hit, _ball.boosted.emit]:
		await _drop(20.0, 0.0)
		_press(true)
		await _steps(2)
		_press(false)
		take_over.call()
		_check(not _power.is_active, "a hit or boost ends the charge")
		await _steps(40)
		_check(absf(_ball.linear_velocity.dot(facing)) > 10.0, "and keeps the speed")

	await _drop(20.0, 0.0)
	Input.action_press(&"tilt_right")
	await _steps(15)
	_press(true)
	await _steps(2)
	_press(false)
	Input.action_release(&"tilt_right")
	_check(_ball.linear_velocity.dot(_level.camera_rig.global_basis.x) > charge.launch_speed * 0.9, "or toward the tilt")
	_check(_power.energy < 0.1, "empty after that")
	await _drop(20.0, 0.0)
	_check(_power.energy == 1.0, "ready again after a respawn")
	_level.free()


## Flying past a closed gate must not save the player's place behind it.
func _test_checkpoints() -> void:
	print("  -- closed gates")
	(root.get_node("GameProgress") as PlayerProgress).selected_character = "pip"
	for path: String in ["res://scenes/levels/stage_04.tscn", "res://scenes/levels/stage_05.tscn"]:
		_level = load(path).instantiate()
		root.add_child(_level)
		var stage: Node = _level.get_node("Stage")
		var locked: Array[bool] = []
		for number: int in [1, 2, 3]:
			locked.append((stage.get_node("Checkpoint%d" % number) as Checkpoint).is_locked)
		_check(locked == [true, true, true], "%s: all locked at first" % _level.name)
		for coin: Node in _level.get_node("Coins/Section1").get_children():
			(coin as Collectible).is_collected = true
		_level._update_gates()
		_check(not (stage.get_node("Checkpoint1") as Checkpoint).is_locked
			and (stage.get_node("Checkpoint2") as Checkpoint).is_locked, "the first counts once its gate opens")
		_level.free()


func _start(character: String) -> void:
	(root.get_node("GameProgress") as PlayerProgress).selected_character = character
	_level = Stages.basic()
	root.add_child(_level)
	_ball = _level.ball
	_power = (_ball.get_node("Handling") as CharacterHandling).power
	for _i in 100:
		if _level.state == Level.State.PLAYING and _ball.is_on_ground():
			break
		await physics_frame


## In the air above the middle of the floor, falling at a set speed.
func _drop(height: float, fall_speed: float) -> void:
	_ball.reset_to(Transform3D(Basis.IDENTITY, Vector3(0.0, height, 5.0)))
	await _ball.teleported
	_ball.linear_velocity = Vector3(0.0, fall_speed, 0.0)
	await physics_frame


func _until_over() -> void:
	for _i in 120:
		if not _power.is_active:
			break
		await physics_frame
	await _steps(2)


func _press(pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = &"power"
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _steps(count: int) -> void:
	for _i in count:
		await physics_frame


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
