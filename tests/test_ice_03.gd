extends SceneTree
## Headless check for World 2's third stage: up a cliff over thin ice and down
## the other side. A bot clears it three times without falling out: down the
## chute, carrying the shard, and as fast as it dares in Time Attack, where
## there are no coins to follow. Also checks that a fall from the climb only
## costs a level, that the shard can't be seen from the way, and that Pip can't
## fly past half of the stage.
## Run: godot --headless --path . --script res://tests/test_ice_03.gd
## Add "-- chute", "-- shard", "-- time", "-- falls", "-- hidden", "-- fly_climb",
## "-- fly_high", "-- fly_summit" or "-- fly_drop" to run just one of them.

const StageBot := preload("res://tests/stage_bot.gd")
const STAGE_PATH := "res://scenes/levels/ice_03.tscn"
## How fast it takes the icy ramps.
const RUN_UP_SPEED: float = 10.0

## Where Pip takes off, near the edges of these floors.
const FLY_FROM: Dictionary[String, Array] = {
	"fly_climb": [["StartPad", Vector3(3.0, 0.0, -1.0)], ["FirstPad", Vector3(5.0, 0.0, -1.0)]],
	"fly_high": [["LandingOne", Vector3(2.0, 0.0, -1.0)], ["LandingTwo", Vector3(2.0, 0.0, -1.0)], ["HighPad", Vector3(0.0, 0.0, -1.0)]],
	"fly_summit": [["Summit", Vector3(-4.0, 0.0, -1.0)], ["Summit", Vector3(4.0, 0.0, -1.0)]],
	"fly_drop": [["DropPad", Vector3(0.0, 0.0, -1.0)]],
}

enum Way { CHUTE, SHARD, TIME_ATTACK }

var _failures: int = 0
var _level: Level
var _bot: StageBot
var _respawns: int = 0


func _initialize() -> void:
	await StageBot.choose_character(self)
	await process_frame
	var only: PackedStringArray = OS.get_cmdline_user_args()
	var names: Array[String] = ["chute", "shard", "time"]
	var chosen: Array[String] = names.filter(func(n: String) -> bool: return only.has(n))
	for way: String in names if only.is_empty() else chosen:
		await _play(names.find(way) as Way)
	if only.is_empty() or only.has("falls"):
		await _test_falls()
	if only.is_empty() or only.has("hidden"):
		await _test_hidden()
	for part: String in FLY_FROM:
		if only.is_empty() or only.has(part):
			await _test_flying(FLY_FROM[part])
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _play(way: Way) -> void:
	print("  -- %s" % ["down the chute", "with the shard", "Time Attack"][way])
	await _open(way == Way.TIME_ATTACK)
	if way == Way.TIME_ATTACK:
		_check(_level.get_coins_total() == 0 and not _level.has_shard(), "no coins or shard")
		_bot.speed = 7.0
	else:
		_check(_level.get_coins_total() == 12 and _level.has_shard(), "12 coins and a shard")
		var gate: SectionGate = _level.get_node("Stage/Gate")
		_check(not gate.is_open and gate.section.get_child_count() == 8 and (_level.get_node("Stage/Checkpoint") as Checkpoint).is_locked, "8 coins open the gate before the checkpoint")
	await _climb()
	_note("summit")
	if way != Way.TIME_ATTACK:
		_check((_level.get_node("Stage/Gate") as SectionGate).is_open, "the gate opens%s" % _missed_coins())
	if way == Way.CHUTE:
		await _take_chute()
	else:
		await _take_secret_way(way == Way.SHARD)
	_note("above the last path")
	await _finish(way)
	_bot.release()
	_check(_bot.falls == 0, "bot never falls out")
	_check(_bot.completed == 1 and _level.coins_collected == _level.get_coins_total(), "bot clears the stage (%d coins)" % _level.coins_collected)
	if way == Way.SHARD:
		_check(_level.is_shard_obtained(), "shard secured")
	_note("goal")
	var timer: LevelTimer = _level.level_timer
	if way != Way.TIME_ATTACK:
		print("       cleared with %.1f s of %.0f s left, %d damage" % [timer.time_remaining, timer.time_limit, _level.damage_taken])
		_check(timer.time_remaining > timer.time_limit * 0.4, "with time to spare")
	await _close()


func _open(time_attack: bool) -> void:
	(root.get_node(^"GameProgress") as PlayerProgress).is_time_attack = time_attack
	_level = load(STAGE_PATH).instantiate()
	_check(ResourceLoader.exists(_level.next_level_path), "leads on")
	_level.next_level_path = ""  # restart instead, so the test stays here
	_level.ball_respawned.connect(func() -> void: _respawns += 1)
	_level.goal_sequence.orbit_duration = 0.3
	_level.goal_sequence.float_duration = 0.2
	_level.start_sequence = null
	_level.results_screen = null
	if not time_attack:
		_check("thin ice" in _level.intro_dialogue.pages[0], "the intro explains thin ice")
	_level.intro_dialogue = null
	root.add_child(_level)
	await _wait_until(func() -> bool: return _level.state == Level.State.PLAYING, 200)
	_bot = StageBot.new(_level, self)
	_bot.speed = 5.0


func _close() -> void:
	(root.get_node(^"GameProgress") as PlayerProgress).is_time_attack = false
	_level.free()
	for _i in 10:
		await process_frame  # let sounds finish releasing


## Over the pool and up all the ramps, trying again from wherever a fall ends.
func _climb() -> void:
	await _collect(1, Vector3(-1.8, 0.0, -5.0))
	await _bot.go(_at("FirstPad", Vector3(-4.0, 0.0, -2.2)))
	await _bot.attempt(_climb_on, func() -> bool: return _is_on("Summit") and _missed_coins().is_empty(), 12)
	print("       ramps taken: %d" % _bot.tries)


## The next ramp from here, or an earlier one if a coin is missing there.
func _climb_on() -> void:
	var normal_speed: float = _bot.speed
	var missing: int = _first_missing_coin()
	if _is_on("LandingTwo") and missing >= 6:
		await _bot.go(_at("LandingTwo", Vector3(-1.5, 0.0, -5.0)))
		await _bot.settle(_at("LandingTwo", Vector3(-1.8, 0.0, -7.2)))
		_bot.speed = RUN_UP_SPEED
		await _through(_coin(6, _at("RampFour", Vector3(6.0, 0.0, 0.0))))
		await _through(_at("RampFour", Vector3(11.5, 0.0, 0.0)))
		_bot.speed = normal_speed
		await _through(_at("HighIceA", Vector3(0.0, 0.0, 0.9)))
		await _through(_coin(7, _at("HighIceB", Vector3(0.0, 0.0, -0.5))))
		await _through(_at("HighIceC", Vector3(0.0, 0.0, 0.8)))
		await _climb_ramp_five()
	elif _is_on("HighPad"):
		await _bot.settle(_at("HighPad", Vector3(-1.0, 0.0, -2.5)))
		await _climb_ramp_five()
	elif _is_on("MidPad") and missing >= 5:
		await _bot.go(_at("MidPad", Vector3(0.0, 0.0, -7.5)))
		await _bot.settle(_at("MidPad", Vector3(1.0, 0.0, -2.5)))
		await _climb_ramp_three()
	elif _is_on("CatchLedge"):
		await _bot.go(_at("MidPad", Vector3(0.0, 0.0, -7.5)))
	elif _is_on("PoolFloor"):
		await _leave_pool()
	elif _is_on("LandingOne") and missing >= 4:
		await _bot.settle(_at("LandingOne", Vector3(1.0, 0.0, -8.5)))
		_bot.speed = RUN_UP_SPEED
		await _through(_at("RampTwo", Vector3(-7.0, 0.0, 0.0)))
		await _through(_at("ClimbIceA", Vector3(0.0, 0.0, -0.5)))
		await _through(_coin(4, _at("ClimbIceB", Vector3(0.0, 0.0, 0.5))))
		await _climb_ramp_three()
	else:
		await _bot.settle(_at("FirstPad", Vector3(-4.0, 0.0, -2.2)))
		_bot.speed = RUN_UP_SPEED
		await _through(_coin(2, Vector3(14.0, 0.0, -11.7)))
		await _through(_coin(3, Vector3(20.0, 0.0, -12.7)))
		_bot.speed = normal_speed
		await _through(_at("LandingOne", Vector3(-1.0, 0.0, -2.7)))
	_bot.speed = normal_speed


func _leave_pool() -> void:
	await _bot.go(_at("PoolFloor", Vector3(-3.0, 0.0, -1.1)))
	await _bot.go(_at("PoolRamp", Vector3(0.0, 0.0, 0.4)))
	await _bot.go(_at("FirstPad", Vector3(4.0, 0.0, -2.0)))


func _climb_ramp_five() -> void:
	_bot.speed = RUN_UP_SPEED
	await _through(_coin(8, _at("RampFive", Vector3(5.0, 0.0, 0.0))))
	await _through(_at("Summit", Vector3(-5.0, 0.0, -4.5)))


func _climb_ramp_three() -> void:
	_bot.speed = RUN_UP_SPEED
	await _through(_coin(5, _at("RampThree", Vector3(-4.0, 0.0, 0.0))))
	await _through(_at("RampThree", Vector3(-9.0, 0.0, 0.0)))


## On this pad, or at least right above it.
func _is_on(pad: String) -> bool:
	var piece: NarrowBridge = _level.get_node("Stage/" + pad)
	var local: Vector3 = piece.to_local(_level.ball.global_position)
	return absf(local.x) < piece.width * 0.5 + 0.3 and local.z < 0.3 and local.z > -piece.length - 0.3 and local.y > 0.0 and local.y < 2.5


## 9 = none before the gate.
func _first_missing_coin() -> int:
	for number in range(1, 9):
		if _level.get_coins_total() > 0 and _coin(number, Vector3.INF) != Vector3.INF and not (_level.find_child("Coin%d" % number, true, false) as Coin).is_collected:
			return number
	return 9


func _take_chute() -> void:
	await _bot.go(_at("Summit", Vector3(2.0, 0.0, -4.5)))
	var chute: HalfPipe = _level.get_node("Stage/Chute")
	for i in range(1, 11):
		await _bot.dash(chute.global_transform * chute.centre_line_transform(chute.length * i / 10.0).origin, 7.0)
	await _bot.go(_at("ChuteSnow", Vector3.ZERO))
	await _bot.wait_at(_at("DropIceA", Vector3.ZERO), _is_below.bind(_at("LowPad", Vector3.UP * 2.0).y))


## Breaks the ice beside the summit and takes the narrow path below.
func _take_secret_way(with_shard: bool) -> void:
	await _bot.go(_at("SecretIce", Vector3(0.0, 0.0, -3.0)))
	await _bot.wait_at(_at("SecretIce", Vector3.ZERO), _is_below.bind(_at("ShardLedge", Vector3.UP * 2.0).y))
	if with_shard:
		await _visit_cave()
	await _bot.go(_at("Shortcut", Vector3(0.0, 0.0, -1.0)))
	await _through(_at("Shortcut", Vector3(0.0, 0.0, 8.0)))
	await _bot.go(_at("Shortcut", Vector3(0.0, 0.0, 12.5)))


## Behind the waterfall, over thin ice to the shard and back again.
func _visit_cave() -> void:
	var normal_speed: float = _bot.speed
	await _bot.go(_at("CavePath", Vector3(0.0, 0.0, -15.8)))
	_bot.speed = 6.0
	for ice: String in ["CaveIceA", "CaveIceB", "CaveIceC", "CaveIceD"]:
		await _through(_at(ice, Vector3(0.0, 0.0, 0.7 if ice in ["CaveIceB", "CaveIceD"] else -0.7)))
	await _bot.go(_at("CaveRest", Vector3(-2.5, 0.0, 0.0)))
	for ice: String in ["CaveIceE", "CaveIceF"]:
		await _through(_at(ice, Vector3(0.0, 0.0, 0.7 if ice == "CaveIceE" else -0.7)))
	await _bot.go((_level.get_node("StarShard") as Node3D).global_position)
	_check(_level.shard_held, "the cave behind the waterfall leads to the shard")
	await _bot.go(_at("ShardPad", Vector3(-1.5, 0.0, 0.0)))
	for ice: String in ["CaveIceF", "CaveIceE"]:
		await _through(_at(ice, Vector3(0.0, 0.0, 0.7 if ice == "CaveIceE" else -0.7)))
	await _bot.go(_at("CaveRest", Vector3(-2.5, 0.0, 0.0)))
	for ice: String in ["CaveIceD", "CaveIceC", "CaveIceB", "CaveIceA"]:
		await _through(_at(ice, Vector3(0.0, 0.0, 0.7 if ice in ["CaveIceB", "CaveIceD"] else -0.7)))
	await _bot.go(_at("CavePath", Vector3(0.0, 0.0, -15.0)))
	_bot.speed = normal_speed
	await _bot.go(_at("ShardLedge", Vector3(0.0, 0.0, -8.0)))
	_note("back from the cave")


func _finish(way: Way) -> void:
	if way == Way.TIME_ATTACK:
		# Off the open edge instead of waiting for the ice to break.
		await _bot.go(_at("LastRamp", Vector3(0.0, 0.0, -1.5)))
		await _through(_at("LastRamp", Vector3(0.0, 0.0, 1.0)))
	else:
		if way == Way.SHARD:
			await _bot.wait_at(_at("DropIceA", Vector3.ZERO), _is_below.bind(_at("LowPad", Vector3.UP * 2.0).y))
		await _bot.go(_coin(9, Vector3.ZERO))
		await _bot.go(_at("LastRamp", Vector3(0.0, 0.0, -1.5)))
	await _collect(10, _at("LastRamp", Vector3(0.0, 0.0, 7.0)))
	await _bot.go(_at("LastStop", Vector3(0.0, 0.0, 1.5)))
	await _through(_at("LastIceA", Vector3(0.9, 0.0, 0.0)))
	await _collect(11, _at("LastIceB", Vector3(-0.9, 0.0, 0.0)))
	await _through(_at("LastIceC", Vector3(0.9, 0.0, 0.0)))
	await _through(_at("LastIceD", Vector3(-0.9, 0.0, 0.0)))
	await _through(_at("LastIceE", Vector3(0.9, 0.0, 0.0)))
	await _bot.go(_at("ShipStop", Vector3(0.0, 0.0, 2.5)))
	await _through(_at("LastIceF", Vector3(0.7, 0.0, 0.0)))
	await _collect(12, _at("LastIceG", Vector3(-0.7, 0.0, 0.0)))
	await _through(_at("LastIceH", Vector3(0.7, 0.0, 0.0)))
	await _through(_at("LastIceI", Vector3(-0.7, 0.0, 0.0)))
	await _bot.go((_level.get_node("Goal") as Node3D).global_position + Vector3(0.0, 0.0, 1.0))


## Broken ice and the open side of every ramp have a floor below.
func _test_falls() -> void:
	print("  -- falls on the climb")
	await _open(false)
	for piece: String in ["PoolIceB", "ClimbIceA", "ClimbIceB", "SlopeIceA", "SlopeIceB", "HighIceA", "HighIceB", "HighIceC", "SecretIce", "DropIceA", "DropIceB"]:
		_check(_floor_below(_at(piece, Vector3.DOWN * 0.5)), "a floor below %s" % piece)
	for edge: Array in [["RampTwo", Vector3(-4.0, 1.0, 4.0)], ["ClimbIceB", Vector3(0.0, 0.0, 4.0)], ["RampThree", Vector3(-3.0, 1.0, 4.0)],
			["RampFour", Vector3(6.0, 1.0, 4.0)], ["HighIceB", Vector3(0.0, 0.0, 4.0)], ["RampFive", Vector3(2.0, 1.0, 4.0)]]:
		_check(_floor_below(_at(edge[0], edge[1])), "a floor beside %s" % edge[0])
	await _test_camera()
	await _test_standing_start()
	# Out of the pool again by the ramp.
	_level.ball.reset_to(Transform3D(Basis.IDENTITY, _at("PoolFloor", Vector3(-3.0, 0.8, -8.0))))
	await _level.ball.teleported
	_level.camera_rig.snap_to_target(0.0)
	await _leave_pool()
	_bot.release()
	_check(_level.ball.global_position.y > 0.5, "the ramp leads out of the pool")
	await _test_water()
	await _close()


## From all over the way, with the camera's height above the floor.
func _test_hidden() -> void:
	await _open(false)
	var shard: Vector3 = (_level.get_node("StarShard") as Node3D).global_position
	for spot: Array in [["StartPad", Vector3(0.0, 0.0, -4.0)], ["FirstPad", Vector3(0.0, 0.0, -5.0)], ["LandingOne", Vector3(0.0, 0.0, -5.0)],
			["MidPad", Vector3(0.0, 0.0, -5.0)], ["CatchLedge", Vector3(0.0, 0.0, -2.0)], ["LandingTwo", Vector3(0.0, 0.0, -5.0)], ["HighPad", Vector3(0.0, 0.0, -2.0)],
			["Summit", Vector3(-4.0, 0.0, -4.5)], ["Summit", Vector3(4.0, 0.0, -4.5)], ["SecretIce", Vector3.ZERO], ["ShardLedge", Vector3(0.0, 0.0, -2.0)],
			["DropPad", Vector3(0.0, 0.0, -4.0)], ["LowPad", Vector3(0.0, 0.0, -4.0)], ["LastStop", Vector3(0.0, 0.0, 2.0)], ["GoalPad", Vector3(0.0, 0.0, 5.0)]]:
		for height: float in [0.5, 2.7]:
			var sight := PhysicsRayQueryParameters3D.create(_at(spot[0], (spot[1] as Vector3) + Vector3.UP * height), shard, StagePiece.STAGE_LAYER)
			_check(not _level.get_world_3d().direct_space_state.intersect_ray(sight).is_empty(), "no shard to be seen from %s" % spot[0])
	_bot.release()
	await _close()


## Pip can neither fly past the ship nor find a place to rest on it.
func _test_flying(take_offs: Array) -> void:
	var progress: PlayerProgress = root.get_node(^"GameProgress")
	var chosen: String = progress.selected_character
	progress.selected_character = "pip"
	await _open(true)
	var goals: Array[Vector3] = [_at("LastStop", Vector3(0.0, 0.0, 2.0)), _at("ShipStop", Vector3(0.0, 0.0, 2.5)), _at("GoalPad", Vector3(-3.0, 0.0, 5.0)),
		_at("GoalPad", Vector3(3.0, 0.0, 5.0)), Vector3(18.0, 0.0, 37.0), Vector3(30.0, 0.0, 36.0), Vector3(52.0, 0.0, 37.0)]
	for take_off: Array in take_offs:
		var from: Vector3 = _at(take_off[0], take_off[1])
		var is_far: bool = false
		for to: Vector3 in goals:
			for delay: float in [0.0, 0.3]:
				var landed: Vector3 = await _bot.fly(from, to, delay)
				if landed == Vector3.INF or landed.z < 23.0:
					continue
				var rest: Vector3 = await _roll_on()
				print("       from %s to %s: at %s, then at %s" % [take_off[0], to, landed, rest])
				is_far = is_far or rest.y > -2.5
		_check(not is_far, "Pip can't fly past the ship from %s" % take_off[0])
	progress.selected_character = chosen
	_bot.release()
	await _close()


## Where he is by the time that he could fly again, if he heads for the goal.
func _roll_on() -> Vector3:
	var lowest: Vector3 = _level.ball.global_position
	for _i in 150:
		_level.ball.set_gravity_direction(Vector3.DOWN.rotated(Vector3.RIGHT, -deg_to_rad(23.0)))
		await physics_frame
		if _level.ball.global_position.y < lowest.y:
			lowest = _level.ball.global_position
	return lowest


## Beside the way there is only water: the ball goes under, and comes back.
## Three times at most: a fourth fall would be the end of its HP.
func _test_water() -> void:
	var surface: float = (_level.get_node("Camp/Lake") as LavaPool).global_position.y
	for spot: Vector3 in [Vector3(20.0, 0.0, 5.0), _at("LastIceG", Vector3(5.0, 0.0, 0.0)), _at("CaveIceB", Vector3(0.0, 0.0, 3.0))]:
		var respawns: int = _respawns
		_level.ball.reset_to(Transform3D(Basis.IDENTITY, Vector3(spot.x, surface + 4.0, spot.z)))
		await _level.ball.teleported
		await _wait_until(func() -> bool: return _level.state == Level.State.FALLEN, 200)
		var is_at_surface: bool = absf(_level.ball.global_position.y - surface) < 1.0
		await _wait_until(func() -> bool: return _level.ball.global_position.y < surface - _level.ball.ball_radius, 90)
		_check(is_at_surface and _level.ball.global_position.y < surface - _level.ball.ball_radius, "the ball splashes in at %s and sinks" % spot)
		await _wait_until(func() -> bool: return _respawns > respawns and _level.state == Level.State.PLAYING, 600)
		_check(_respawns > respawns and _level.state == Level.State.PLAYING, "and comes back")


## Full tilt from the foot of a ramp, without a run-up.
func _test_standing_start() -> void:
	for piece: String in ["RampOne", "RampTwo", "RampThree", "RampFour", "RampFive"]:
		var ramp: Slope = _level.get_node("Stage/" + piece)
		var foot: Vector3 = ramp.to_global(Vector3(0.0, 0.9, -1.0))
		_level.ball.reset_to(Transform3D(Basis.IDENTITY, foot))
		await _level.ball.teleported
		_level.camera_rig.snap_to_target(ramp.global_basis.get_euler().y)
		var highest: float = 0.0
		Input.action_press("tilt_forward")
		for _i in 50:
			await physics_frame
			highest = maxf(highest, -ramp.to_local(_level.ball.global_position).z)
		_bot.release()
		_check(highest < 1.6, "no getting up %s without a run-up" % piece)


## Rolling away from the frozen waterfall puts the camera on its side.
func _test_camera() -> void:
	var front: float = (_level.get_node("Waterfall") as FrozenWaterfall).global_position.z
	for piece: String in ["LandingTwo", "RampFour", "HighIceA", "RampFive"]:
		_level.ball.reset_to(Transform3D(Basis.IDENTITY, _at(piece, Vector3(0.0, 0.8, -5.0 if piece == "LandingTwo" else -0.5))))
		await _level.ball.teleported
		_level.camera_rig.snap_to_target(PI)
		for _i in 5:
			await process_frame
		_check(_level.camera_rig.get_view().origin.z > front, "the camera stays in front of the waterfall at %s" % piece)


func _floor_below(from: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 11.0, StagePiece.STAGE_LAYER)
	return not _level.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## For the report when the bot has missed one before the gate.
func _missed_coins() -> String:
	if _first_missing_coin() == 9:
		return ""
	var missed: Array = _level.get_node("Coins/Section1").get_children().filter(func(c: Coin) -> bool: return not c.is_collected)
	return "" if missed.is_empty() else " (missed %s)" % [missed.map(func(c: Coin) -> StringName: return c.name)]


func _is_below(height: float) -> bool:
	return _level.ball.global_position.y < height


func _at(piece: String, offset: Vector3) -> Vector3:
	return (_level.get_node("Stage/" + piece) as Node3D).global_position + offset


## Where a coin is, or the given place if there are none.
func _coin(number: int, otherwise: Vector3) -> Vector3:
	var coin := _level.get_node("Coins").find_child("Coin%d" % number, true, false) as Node3D
	return coin.global_position if coin != null and not coin.is_queued_for_deletion() else otherwise


## Rolls through a coin, and turns back for it like a player if it missed.
func _collect(number: int, otherwise: Vector3) -> void:
	await _through(_coin(number, otherwise))
	var coin := _level.get_node("Coins").find_child("Coin%d" % number, true, false) as Coin
	if coin != null and not coin.is_queued_for_deletion() and not coin.is_collected:
		await _bot.wait_at(coin.global_position, func() -> bool: return coin.is_collected)


func _through(point: Vector3) -> void:
	await _bot.dash(point, _bot.speed)


func _note(where: String) -> void:
	var timer: LevelTimer = _level.level_timer
	print("       %s at %.1f s" % [where, timer.elapsed_time])


func _wait_until(condition: Callable, max_frames: int) -> void:
	for _i in max_frames:
		if condition.call():
			return
		await physics_frame


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
