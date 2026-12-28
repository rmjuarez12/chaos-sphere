extends SceneTree
## Headless check for World 2's fourth stage: around a tower and up it, through
## gusts and updrafts. A bot clears it three times without falling out: the
## whole way round, by the leap to the shard, and by the same leap in Time
## Attack, where there are no coins to follow. Also checks that the shard can't be
## seen from the way, and that Pip can't fly up the castle.
## Run: godot --headless --path . --script res://tests/test_ice_04.gd
## Add "-- round", "-- shard", "-- time", "-- layout", "-- hidden", "-- fly_low"
## or "-- fly_high" to run just one of them.

const StageBot := preload("res://tests/stage_bot.gd")
const STAGE_PATH := "res://scenes/levels/ice_04.tscn"
## How fast it takes the icy ramps.
const RUN_UP_SPEED: float = 10.0

## Where Pip takes off, and the floor above that he must not reach from there.
const FLY_FROM: Dictionary[String, Array] = {
	"fly_low": [["CornerNW", "EastPorch"], ["CornerNE", "SouthStop"], ["FootSouth", "SouthStop"]],
	"fly_high": [["WestPorch", "UpperSouth"], ["WestPorch", "UpperSE"], ["UpperNW", "Summit"]],
}

enum Way { ROUND, SHARD, TIME_ATTACK }

var _failures: int = 0
var _level: Level
var _bot: StageBot


func _initialize() -> void:
	await StageBot.choose_character(self)
	await process_frame
	var only: PackedStringArray = OS.get_cmdline_user_args()
	var names: Array[String] = ["round", "shard", "time"]
	var chosen: Array[String] = names.filter(func(n: String) -> bool: return only.has(n))
	for way: String in names if only.is_empty() else chosen:
		await _play(names.find(way) as Way)
	if only.is_empty() or only.has("layout"):
		await _test_layout()
	if only.is_empty() or only.has("hidden"):
		await _test_hidden()
	for part: String in FLY_FROM:
		if only.is_empty() or only.has(part):
			await _test_flying(FLY_FROM[part])
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _play(way: Way) -> void:
	print("  -- %s" % ["all the way round", "with the shard", "Time Attack"][way])
	await _open(way == Way.TIME_ATTACK)
	if way == Way.TIME_ATTACK:
		_check(_level.get_coins_total() == 0 and not _level.has_shard(), "no coins or shard")
		_bot.speed = 6.0
	else:
		_check(_level.get_coins_total() == 12 and _level.has_shard(), "12 coins and a shard")
		var gate: SectionGate = _level.get_node("Stage/Gate")
		_check(not gate.is_open and gate.section.get_child_count() == 8 and (_level.get_node("Stage/Checkpoint") as Checkpoint).is_locked, "8 coins open the gate before the checkpoint")
	await _first_round()
	_note("first round")
	if way != Way.TIME_ATTACK:
		_check((_level.get_node("Stage/Gate") as SectionGate).is_open, "the gate opens%s" % _missed_coins())
	await _second_round(way)
	_bot.release()
	_check(_bot.falls == 0, "bot never falls out")
	_check(_bot.completed == 1 and _level.coins_collected == _level.get_coins_total(), "bot clears the stage (%d coins)" % _level.coins_collected)
	if way == Way.SHARD:
		_check(_level.is_shard_obtained(), "shard secured")
	_note("goal")
	var timer: LevelTimer = _level.level_timer
	if way != Way.TIME_ATTACK:
		print("       cleared with %.1f s of %.0f s left, %d damage" % [timer.time_remaining, timer.time_limit, _level.damage_taken])
		_check(timer.time_remaining > timer.time_limit * 0.2, "with time to spare, even after a fall")
	await _close()


func _open(time_attack: bool) -> void:
	(root.get_node(^"GameProgress") as PlayerProgress).is_time_attack = time_attack
	_level = load(STAGE_PATH).instantiate()
	_check(ResourceLoader.exists(_level.next_level_path), "leads on")
	_level.next_level_path = ""  # restart instead, so the test stays here
	_level.goal_sequence.orbit_duration = 0.3
	_level.goal_sequence.float_duration = 0.2
	_level.start_sequence = null
	_level.results_screen = null
	if not time_attack:
		_check("updrafts" in _level.intro_dialogue.pages[0], "the intro explains the wind")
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


func _first_round() -> void:
	await _bot.go(_at("FootStart", Vector3(4.0, 0.0, -14.0)))
	await _collect(1, _at("GustA", Vector3(2.0, 0.0, -3.0)))
	await _bot.attempt(_first_climb, func() -> bool: return _is_on("CornerSW") and _missed_coins().is_empty(), 14)
	print("       legs: %d" % _bot.tries)
	_bot.speed = 5.0
	await _bot.go(_at("CornerSW", Vector3(-1.5, 0.0, -2.7)))


## The next leg from here, or one from the start if a coin is missing there.
func _first_climb() -> void:
	var normal_speed: float = _bot.speed
	var missing: int = _first_missing_coin()
	if _is_on("CornerNW") and missing >= 3:
		await _bot.settle(_at("CornerNW", Vector3(-0.5, 0.0, -2.2)))
		await _wait_for_gust("GustB")
		await _through(_coin(3, _at("GustB", Vector3(0.0, 0.0, -0.5))))
		_bot.speed = RUN_UP_SPEED
		await _through(_coin(4, _at("RampTwo", Vector3(5.0, 0.0, 0.0))))
		await _through(_at("CornerNE", Vector3(-1.0, 0.0, -5.8)))
	elif _is_on("CornerNE") and missing >= 5:
		await _ride("UpdraftA", "EastPorch", Vector3(0.0, 0.0, -2.0))
	elif (_is_on("EastPorch") or _is_on("EastIce")) and missing >= 6:
		await _bot.settle(_at("EastPorch", Vector3(0.0, 0.0, -1.8)))
		await _wait_for_gust("GustC")
		await _collect(6, _at("GustC", Vector3.ZERO))
		_bot.speed = RUN_UP_SPEED
		await _through(_coin(7, _at("RampThree", Vector3(0.0, 0.0, 6.0))))
		await _through(_at("CornerSE", Vector3(0.0, 0.0, -3.0)))
	elif _is_on("CornerSE") or _is_on("SouthStop") or _is_on("SouthIce"):
		await _bot.settle(_at("SouthStop", Vector3(0.0, 0.0, -2.8)))
		await _wait_for_gust("GustD")
		await _through(_coin(8, _at("GustD", Vector3(-2.0, 0.0, 0.5))))
		await _through(_at("CornerSW", Vector3(6.5, 0.0, -2.7)))
	elif (_is_on("FootWest") and _level.ball.global_position.z > -2.0) or _is_on("FootIce") or _is_on("FootStart"):
		await _bot.settle(_at("FootStart", Vector3(4.0, 0.0, -16.0)))
		await _wait_for_gust("GustA")
		_bot.speed = RUN_UP_SPEED
		await _through(_coin(2, _at("RampOne", Vector3(0.0, 0.0, -6.0))))
		await _through(_at("CornerNW", Vector3(0.0, 0.0, -1.5)))
	else:
		await _walk_back()
	_bot.speed = normal_speed


## Fell to the foot of the tower: round it, back to the first ramp.
func _walk_back() -> void:
	var here: Vector3 = _level.ball.global_position
	if here.z < 0.0 and here.x > -18.0:
		await _bot.go(Vector3(-21.0, 0.0, -21.0))
	elif here.z < -2.0:
		await _bot.go(Vector3(-21.0, 0.0, 0.0))
	elif here.x > -12.0:
		await _bot.go(Vector3(21.0 if here.z < 12.0 else -15.0, 0.0, 21.0))
	else:
		await _bot.go(_at("FootStart", Vector3(4.0, 0.0, -16.0)))


## Up in the wind until it's above the floor there, and then onto it.
func _ride(updraft: String, floor_piece: String, onto: Vector3) -> void:
	var height: float = _at(floor_piece, Vector3.ZERO).y
	await _bot.wait_at(_at(updraft, Vector3.ZERO), func() -> bool: return _level.ball.global_position.y > height + 0.8)
	await _bot.go(_at(floor_piece, onto))
	await _bot.wait_at(_at(floor_piece, onto), func() -> bool: return _level.ball.is_on_ground())


func _wait_for_gust(gust: String) -> void:
	var zone: WindZone = _level.get_node("Stage/" + gust)
	await _bot.wait_at(_level.ball.global_position, func() -> bool: return zone.phase == WindZone.Phase.BLOWING)


func _second_round(way: Way) -> void:
	var normal_speed: float = 6.0 if way == Way.TIME_ATTACK else 5.0
	await _bot.attempt(func() -> void:
		if not _is_on("WestPorch"):
			await _ride("UpdraftB", "WestPorch", Vector3(-2.75, 0.0, -2.0))
		await _bot.settle(_at("WestPorch", Vector3(2.75, 0.0, -1.5)))
		_bot.speed = RUN_UP_SPEED
		await _through(_coin(9, _at("RampFour", Vector3(0.0, 0.0, -6.0))))
		_bot.speed = normal_speed
		await _bot.go(_at("UpperNW", Vector3(0.0, 0.0, -2.0))),
		func() -> bool: return _is_on("UpperNW"))
	print("       ramp four: %d" % _bot.tries)
	_bot.speed = normal_speed
	await _bot.settle(_at("UpperNW", Vector3(1.0, 0.0, -1.9)))
	await _wait_for_gust("GustG")
	await _through(_coin(10, _at("NorthBridge", Vector3(0.0, 0.0, -2.1))))
	await _bot.go(_at("UpperNE", Vector3(0.0, 0.0, -2.5)))
	_note("across the bridge")
	if way != Way.ROUND:
		await _leap(way == Way.SHARD)
	if way != Way.TIME_ATTACK:
		if way == Way.SHARD:
			# Back down for the coins.
			await _bot.go(_at("Summit", Vector3(5.5, 0.0, -11.5)))
			await _bot.wait_at(_at("RampFive", Vector3(0.0, 0.0, 3.0)), func() -> bool: return _level.ball.global_position.y < 24.0 and _level.ball.is_on_ground())
		await _last_ramp()
	var goal: Vector3 = (_level.get_node("Goal") as Node3D).global_position
	if way == Way.TIME_ATTACK:
		await _bot.go(goal + Vector3(0.0, 0.0, -2.5))
	await _through(goal)


func _last_ramp() -> void:
	await _bot.attempt(func() -> void:
		await _bot.settle(_at("UpperNE", Vector3(0.0, 0.0, -3.5)))
		var wind: WindZone = _level.get_node("Stage/HeadWind")
		await _bot.wait_at(_at("UpperNE", Vector3(0.0, 0.0, -3.5)), func() -> bool: return wind.phase == WindZone.Phase.BLOWING)
		await _bot.wait_at(_at("UpperNE", Vector3(0.0, 0.0, -3.5)), func() -> bool: return wind.phase == WindZone.Phase.CALM)
		_bot.speed = RUN_UP_SPEED
		await _through(_coin(11, _at("RampFive", Vector3(0.0, 0.0, 8.0))))
		_bot.speed = 5.0
		await _bot.go(_at("UpperSE", Vector3(0.0, 0.0, -2.5))),
		func() -> bool: return _is_on("UpperSE"))
	print("       ramp five: %d" % _bot.tries)
	await _ride("UpdraftD", "Summit", Vector3(0.0, 0.0, -1.5))
	await _collect(12, _at("Summit", Vector3(0.0, 0.0, -2.0)))


## Off the edge into the updraft beside the tower, up to the ledge and down
## the narrow slope to the summit.
func _leap(with_shard: bool) -> void:
	var height: float = _at("ShardLedge", Vector3.UP * 0.8).y
	_bot.speed = 7.0
	await _bot.wait_at(_at("UpdraftC", Vector3.ZERO), func() -> bool: return _level.ball.global_position.y > height)
	await _bot.go(_at("ShardLedge", Vector3(0.0, 0.0, -2.5)))
	_bot.speed = 5.0
	if with_shard:
		await _visit_balcony()
	_note("ledge")
	await _bot.go(_at("Shortcut", Vector3(0.3, 0.0, -0.3)))
	_bot.speed = 4.0
	await _bot.go(_at("Shortcut", Vector3(-7.6, 0.0, 6.8)))
	await _bot.go(_at("Summit", Vector3(3.0, 0.0, -13.0)))
	_bot.speed = 5.0


## Over the bridge in the side winds and around the back of the tower.
func _visit_balcony() -> void:
	await _bot.settle(_at("BalconyBridge", Vector3(0.0, 0.0, 1.0)))
	await _cross("GustI", _at("BalconyBridge", Vector3(0.0, 0.0, -8.6)))
	await _cross("GustJ", _at("BalconyTurn", Vector3(0.0, 0.0, -2.9)))
	await _bot.go(_at("BalconyWalk", Vector3(1.0, 0.0, 0.0)))
	await _bot.go(_at("ShardBalcony", Vector3(-2.5, 0.0, -3.7)))
	await _bot.go((_level.get_node("StarShard") as Node3D).global_position)
	_check(_level.shard_held, "the balcony has the shard")
	_note("shard")
	await _bot.go(_at("ShardBalcony", Vector3(-2.5, 0.0, -3.4)))
	await _bot.go(_at("BalconyTurn", Vector3(0.0, 0.0, -2.9)))
	await _cross("GustJ", _at("BalconyBridge", Vector3(0.0, 0.0, -8.6)))
	await _cross("GustI", _at("ShardLedge", Vector3(1.3, 0.0, -4.0)))


## Past a gust right after it has blown.
func _cross(gust: String, to: Vector3) -> void:
	var zone: WindZone = _level.get_node("Stage/" + gust)
	var here: Vector3 = _level.ball.global_position
	for phase: WindZone.Phase in [WindZone.Phase.BLOWING, WindZone.Phase.CALM] as Array[WindZone.Phase]:
		await _bot.wait_at(here, func() -> bool: return zone.phase == phase)
	await _bot.go(to)


func _test_layout() -> void:
	print("  -- the tower")
	await _open(false)
	for piece: String in ["RampOne", "GustB", "RampTwo", "GustC", "RampThree", "GustD", "GustE", "GustF", "GustG", "GustH", "RampFive", "UpdraftC"]:
		var node: Node3D = _level.get_node("Stage/" + piece)
		var outward: Vector3 = (node.global_position * Vector3(1.0, 0.0, 1.0)).normalized()
		if absf(node.global_position.x) > absf(node.global_position.z):
			outward = Vector3(signf(outward.x), 0.0, 0.0)
		else:
			outward = Vector3(0.0, 0.0, signf(outward.z))
		_check(_floor_below(node.global_position + outward * 3.6 + Vector3.UP), "a floor below the edge at %s" % piece)
	for gust: String in ["GustA", "GustB", "GustC", "GustD", "GustE", "GustF", "GustG", "GustH", "HeadWind", "TailWind"]:
		var zone: WindZone = _level.get_node("Stage/" + gust)
		_check(zone.warning_time >= 0.7 and zone.calm_time >= 1.5, "%s warns, and leaves time to get by" % gust)
	await _test_windsocks()
	await _close()


## Every gust has a windsock that hangs while it's calm and stands out in it.
func _test_windsocks() -> void:
	for zone: WindZone in _level.get_node("Stage").find_children("*", "Area3D", false, false).filter(func(n: Node) -> bool: return n is WindZone and not (n as WindZone).is_steady()):
		var sock := _level.get_node_or_null("Camp/Sock" + zone.name) as Windsock
		_check(sock != null and sock.wind == zone, "%s has a windsock" % zone.name)
		if sock == null:
			continue
		await _wait_until(func() -> bool: return zone.phase == WindZone.Phase.CALM, 400)
		await _wait_until(func() -> bool: return zone.phase == WindZone.Phase.WARNING, 400)
		var calm: Vector3 = _get_sock_way(sock)
		await _wait_until(func() -> bool: return zone.phase == WindZone.Phase.BLOWING, 100)
		await _wait_until(func() -> bool: return _get_sock_way(sock).dot(zone.get_wind_direction()) > 0.9, 60)
		_check(calm.y < -0.75 and _get_sock_way(sock).dot(zone.get_wind_direction()) > 0.9, "and it shows the wind (%.2f, %.2f)" % [calm.y, _get_sock_way(sock).dot(zone.get_wind_direction())])


func _get_sock_way(sock: Windsock) -> Vector3:
	return -(sock.find_child("Joint0", true, false) as Node3D).global_basis.z


## From all over the way, near the floor and from the camera's height.
func _test_hidden() -> void:
	await _open(false)
	var shard: Vector3 = (_level.get_node("StarShard") as Node3D).global_position
	for piece: String in ["FootStart", "FootWest", "FootEast", "FootSouth", "FootNorth", "CornerNW", "CornerNE", "EastPorch", "CornerSE", "CornerSW", "WestPorch",
			"UpperNW", "NorthBridge", "UpperNE", "UpperSE", "UpperSouth", "Summit", "ShardLedge"]:
		var floor_piece: NarrowBridge = _level.get_node("Stage/" + piece)
		var is_hidden: bool = true
		for across: float in [-0.4, 0.0, 0.4]:
			for along: float in [0.1, 0.5, 0.9]:
				for height: float in [0.5, 3.3]:
					var from: Vector3 = floor_piece.to_global(Vector3(across * floor_piece.width, height, -along * floor_piece.length))
					var sight := PhysicsRayQueryParameters3D.create(from, shard, StagePiece.STAGE_LAYER)
					if _level.get_world_3d().direct_space_state.intersect_ray(sight).is_empty():
						is_hidden = false
						print("       seen from %s" % from)
		_check(is_hidden, "no shard to be seen from %s" % piece)
	_bot.release()
	await _close()


func _test_flying(routes: Array) -> void:
	var progress: PlayerProgress = root.get_node(^"GameProgress")
	var chosen: String = progress.selected_character
	progress.selected_character = "pip"
	await _open(true)
	for route: Array in routes:
		var pad: NarrowBridge = _level.get_node("Stage/" + route[0])
		var from: Vector3 = pad.to_global(Vector3(0.0, 0.0, -pad.length * 0.5))
		var above: NarrowBridge = _level.get_node("Stage/" + route[1])
		var goals: Array[Vector3] = [above.to_global(Vector3(0.0, 0.0, -above.length * 0.5))]
		for i: int in 8:
			goals.append(from + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 8.0) * 10.0)
		var is_up_there: bool = false
		for goal: Vector3 in goals:
			var landed: Vector3 = await _bot.fly(from, goal, 0.0)
			if landed == Vector3.INF:
				continue
			# On the floor itself, or on the rails around it.
			var local: Vector3 = above.to_local(landed)
			if local.y > 0.0 and absf(local.x) < above.width * 0.5 + 0.8 and local.z < 0.8 and local.z > -above.length - 0.8:
				is_up_there = true
				print("       from %s he lands at %s" % [route[0], landed])
		_check(not is_up_there, "Pip can't fly from %s up to %s" % [route[0], route[1]])
	progress.selected_character = chosen
	_bot.release()
	await _close()

## On this floor, or at least right above it.
func _is_on(pad: String) -> bool:
	var piece: NarrowBridge = _level.get_node("Stage/" + pad)
	var local: Vector3 = piece.to_local(_level.ball.global_position)
	return absf(local.x) < piece.width * 0.5 + 0.3 and local.z < 0.3 and local.z > -piece.length - 0.3 and local.y > 0.0 and local.y < 2.0


## 9 = none before the gate.
func _first_missing_coin() -> int:
	for number in range(1, 9):
		if _level.get_coins_total() > 0 and _coin(number, Vector3.INF) != Vector3.INF and not (_level.find_child("Coin%d" % number, true, false) as Coin).is_collected:
			return number
	return 9


func _floor_below(from: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 30.0, StagePiece.STAGE_LAYER)
	return not _level.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## For the report when the bot has missed one before the gate.
func _missed_coins() -> String:
	if _first_missing_coin() == 9:
		return ""
	var missed: Array = _level.get_node("Coins/Section1").get_children().filter(func(c: Coin) -> bool: return not c.is_collected)
	return "" if missed.is_empty() else " (missed %s)" % [missed.map(func(c: Coin) -> StringName: return c.name)]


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
