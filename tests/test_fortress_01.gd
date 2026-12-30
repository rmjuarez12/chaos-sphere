extends SceneTree
## Headless check for World 5's first stage: up through the walls of the Warden's
## fortress, on drawbridges and through gates that a golden plate opens for a while. A
## bot clears it three times without falling out: with every coin, by way of the
## shard, and in Time Attack. Also checks the plates and what they open, that nothing
## closes for good, and that Pip can't fly past a gate.
## Run: godot --headless --path . --script res://tests/test_fortress_01.gd
## Add "-- coins", "-- shard", "-- time", "-- back", "-- plates", "-- hidden" or
## "-- fly" to run just one of them, and "log" to see where each flight lands.

const StageBot := preload("res://tests/stage_bot.gd")
const STAGE_PATH := "res://scenes/levels/fortress_01.tscn"

enum Way { COINS, SHARD, TIME_ATTACK }

## The flat floors that begin each part of the climb, in order.
const PARTS: PackedStringArray = ["StartPad", "Ward", "PadA", "Court", "PadE", "PadG", "CornerC", "PadH", "KeepHall"]

var _failures: int = 0
var _level: Level
var _bot: StageBot


func _initialize() -> void:
	await StageBot.choose_character(self)
	await process_frame
	var only: PackedStringArray = OS.get_cmdline_user_args()
	var names: Array[String] = ["coins", "shard", "time"]
	var chosen: Array[String] = names.filter(func(n: String) -> bool: return only.has(n))
	var plays_all: bool = chosen.is_empty() and not only.has("back") and not only.has("fly") and not only.has("hidden") and not only.has("plates")
	for way: String in names if plays_all else chosen:
		await _play(names.find(way) as Way)
	if plays_all or only.has("back"):
		await _test_way_back()
	if plays_all or only.has("plates"):
		await _test_plates()
	if plays_all or only.has("hidden"):
		await _test_hidden()
	if plays_all or only.has("fly"):
		await _test_flying()
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _play(way: Way) -> void:
	print("  -- %s" % ["every coin", "with the shard", "Time Attack"][way])
	var is_time_attack: bool = way == Way.TIME_ATTACK
	await _open(is_time_attack)
	if is_time_attack:
		_check(_level.get_coins_total() == 0 and not _level.has_shard(), "no coins or shard")
	else:
		_check(_level.get_coins_total() == 15 and _level.has_shard(), "15 coins and a shard")
		for part: String in ["One", "Two"]:
			_check(not (_level.get_node("Stage/Gate" + part) as SectionGate).is_open, "gate %s is closed" % part)
	await _into_the_ward(way)
	_note("first gate")
	await _over_the_spur()
	_note("second gate")
	await _up_to_the_keep()
	_bot.release()
	_note("goal")
	_check(_bot.falls == 0 and _level.damage_taken == 0, "bot never falls out")
	_check(_bot.completed == 1 and _level.coins_collected == _level.get_coins_total(), "bot clears the stage (%d coins)%s" % [_level.coins_collected, _missed_coins()])
	if way == Way.SHARD:
		_check(_level.is_shard_obtained(), "shard secured")
	if not is_time_attack:
		var timer: LevelTimer = _level.level_timer
		_check(timer.time_remaining > timer.time_limit * 0.4, "with time to spare (%.0f of %.0f s)" % [timer.time_remaining, timer.time_limit])
	await _close()


func _into_the_ward(way: Way) -> void:
	await _bot.go(_coin(1, _at("StartPad", 0.0, 9.0)))
	await _bot.go(_at("PlateA", 0.0))
	await _wait_open("BridgeA", _at("StartPad", 0.0, 13.0))
	await _through(_at("Ward", 0.0, 6.0))
	await _bot.go(_coin(2, _at("Ward", 0.0, 9.0)))
	if way == Way.SHARD:
		await _to_the_shard()
	await _bot.go(_at("PlateB", 0.0))
	await _through(_at("Ward", 5.0, 13.0))
	await _through(_coin(3, _at("Ward", 6.0, 15.0)))
	await _through(_at("Ward", 0.0, 18.6))
	await _through(_coin(4, _at("Ward", -6.0, 22.5)))
	await _through(_at("Ward", -3.0, 26.0))
	await _through(_at("Ward", 0.0, 29.0))
	await _through(_at("Passage", 0.0, 4.5))
	_check_passed("GateB", "PlateB", "through the first gate in time")
	if _level.get_coins_total() > 0:
		await _bot.go(_at("Ward", 0.0, 28.0))
		await _bot.go(_at("Ward", -6.5, 24.0))
		await _bot.go(_at("Ward", -5.0, 19.0))
		await _bot.go(_coin(5, Vector3.ZERO))
		await _bot.go(_at("Ward", -5.0, 19.0))
		await _bot.go(_at("Ward", -6.5, 24.0))
		await _bot.go(_at("Ward", 0.0, 28.0))
		await _bot.go(_at("Passage", 0.0, 4.5))
	await _through(_coin(6, _at("RampA", 0.0, 12.0)))
	await _bot.go(_at("PadA", 0.0, 2.0))


func _to_the_shard() -> void:
	var speed: float = _bot.speed
	_bot.speed = 6.5
	await _bot.go(_at("PlateShard", 0.0))
	await _through(_at("Ward", 7.0, 15.0))
	await _through(_at("Ward", 0.0, 18.8))
	await _bot.go(_at("Ward", -5.0, 22.0))
	await _bot.go(_at("Ward", 0.0, 26.3))
	await _through(_at("Ward", 7.0, 26.8))
	await _bot.go(_at("ShardStep", 0.0, 4.5))
	_check_passed("GateShard", "PlateShard", "through the small door in time")
	_bot.speed = 3.0
	await _bot.go(_at("ShardStep", 0.0, 7.0))
	await _bot.go(_at("ShardWalk", 0.0, 6.0))
	await _bot.go((_level.get_node("StarShard") as Node3D).global_position)
	_check(_level.shard_held, "to the shard behind the wall")
	await _bot.go(_at("ShardWalk", 0.0, 6.0))
	await _bot.go(_at("ShardStep", 0.0, 7.0))
	await _bot.go(_at("Ward", 7.0, 26.8))
	_bot.speed = speed
	await _bot.go(_at("Ward", -5.0, 25.5))
	await _bot.go(_at("Ward", -6.0, 20.0))
	await _bot.go(_at("Ward", 0.0, 18.8))
	await _bot.go(_at("Ward", 6.0, 17.5))
	await _bot.go(_at("Ward", 6.0, 12.5))


func _over_the_spur() -> void:
	await _bot.go(_at("PlateC", 0.0))
	await _wait_open("BridgeC", _at("PadA", 0.0, 14.0))
	await _through(_at("Court", 0.0, 6.0))
	await _bot.go(_coin(8, _at("Court", 0.0, 8.0)))
	await _bot.go(_at("Court", -4.0, 11.0))
	var speed: float = _bot.speed
	_bot.speed = 4.5
	await _bot.go(_coin(7, _at("Spur", 0.0, 5.0)))
	await _bot.go(_at("PlateD", 0.0))
	_bot.speed = 5.5
	await _through(_at("Spur", 0.0, 1.0))
	await _through(_at("Court", -1.5, 14.0))
	await _through(_at("Court", 0.0, 19.0))
	await _through(_at("PassageB", 0.0, 4.5))
	_check_passed("GateD", "PlateD", "back from the spur in time")
	_bot.speed = speed
	await _through(_coin(9, _at("RampB", 0.0, 11.0)))
	await _bot.go(_at("PadE", 0.0, 3.0))
	await _bot.go(_at("PlateE", 0.0))
	await _wait_open("BridgeE", _at("PadE", 0.0, 8.0))
	await _through(_at("Isle", 0.0, 4.0))
	if _level.get_coins_total() > 0:
		await _bot.go(_coin(10, Vector3.ZERO))
		await _bot.go(_at("PlateF", 0.0))
	await _wait_open("BridgeF", _at("Isle", 0.0, 7.2))
	await _through(_at("PadG", 0.0, 6.0))


func _up_to_the_keep() -> void:
	await _bot.go(_at("PlateG", 0.0))
	await _through(_at("RampC", 0.0, 1.0))
	await _through(_at("RampC", 0.0, 15.0))
	await _bot.go(_at("CornerC", 1.0, 5.0))
	await _through(_at("RampD", 0.0, 15.0))
	await _bot.go(_at("CornerD", 0.0, 5.5))
	await _through(_at("CornerD", 0.0, 10.0))
	await _bot.go(_at("PadH", 0.0, 6.0))
	_check_passed("GateG", "PlateG", "up both ramps in time")
	if _level.get_coins_total() > 0:
		await _bot.go(_at("CornerD", 0.0, 7.0))
		await _bot.go(_at("CornerD", 0.0, 5.0))
		await _bot.go(_coin(12, Vector3.ZERO))
		await _bot.go(_at("CornerC", 0.0, 5.0))
		await _bot.go(_coin(11, Vector3.ZERO))
		await _bot.go(_at("CornerC", 0.0, 5.0))
		await _through(_at("RampD", 0.0, 15.0))
		await _bot.go(_at("CornerD", 0.0, 5.0))
		await _bot.go(_at("CornerD", 0.0, 9.0))
		await _bot.go(_at("PadH", 0.0, 5.0))
		await _bot.go(_coin(13, Vector3.ZERO))
		await _bot.go(_coin(14, Vector3.ZERO))
	await _bot.go(_at("PlateH", 0.0))
	await _wait_open("BridgeH", _at("PadH", 0.0, 14.0))
	await _through(_at("KeepHall", 0.0, 7.0))
	await _bot.go(_coin(15, _at("KeepHall", 0.0, 9.0)))
	var goal: Vector3 = (_level.get_node("Goal") as Node3D).global_position
	await _bot.go(goal + Vector3(0.0, 0.0, 2.5))
	await _bot.go(goal)


func _check_passed(piece: String, plate: String, text: String) -> void:
	var left: float = (_level.get_node("Stage/" + plate) as PressurePlate).time_left
	_check((_level.get_node("Stage/" + piece) as Portcullis).is_passed, "%s (%.1f s left)" % [text, left])


func _wait_open(piece: String, at: Vector3) -> void:
	await _bot.wait_at(at, func() -> bool: return (_level.get_node("Stage/" + piece) as PlateDriven).openness >= 0.99)


## From the end back to the start: whatever was passed stays open.
func _test_way_back() -> void:
	print("  -- the ways back")
	await _open(false)
	await _into_the_ward(Way.COINS)
	_check(_bot.falls == 0, "up to the first gate")
	await _wait(900)
	for piece: String in ["BridgeA", "GateB"]:
		_check((_level.get_node("Stage/" + piece) as PlateDriven).openness == 1.0, "%s is still open long after" % piece)
	_check((_level.get_node("Stage/PlateB") as PressurePlate).is_done and not (_level.get_node("Stage/PlateC") as PressurePlate).is_done, "a plate that's done keeps its light")
	await _close()


## They close again if nobody makes it, but never with the ball on or under them.
func _test_plates() -> void:
	print("  -- plates, bridges and gates")
	await _open(false)
	_level.fall_damage = 0
	var bridge: Drawbridge = _level.get_node("Stage/BridgeA")
	var plate: PressurePlate = _level.get_node("Stage/PlateA")
	_check(bridge.openness == 0.0 and _is_solid(_at("BridgeA", 0.0, -6.0) + Vector3.UP * 3.0, _at("BridgeA", 0.0, 6.0) + Vector3.UP * 3.0), "a raised bridge closes the gateway")
	await _put_ball(_at("PlateA", 0.0) + Vector3.UP * 0.8)
	await _wait(120)
	_check(bridge.openness == 1.0 and plate.get_share() == 1.0, "a plate lets it down, and counts only once the ball is off")
	await _put_ball(_at("StartPad", 0.0, 3.0) + Vector3.UP * 0.8)
	await _wait(int(plate.hold_duration * 60.0) - 60)
	_check(bridge.openness == 1.0 and plate.get_share() < 0.2, "nearly run out, still down")
	await _wait(240)
	_check(bridge.openness == 0.0 and not bridge.is_passed, "then it goes up again")
	for along: float in [-7.5, -2.0]:
		await _put_ball(_at("PlateA", 0.0) + Vector3.UP * 0.8)
		await _wait(100)
		await _put_ball(_at("BridgeA", 0.0, along) + Vector3.UP * 0.8)
		await _wait(5)
		plate.time_left = 0.02
		await _wait(120)
		_check(bridge.openness > 0.9 and _level.ball.global_position.y < 1.0, "it waits for a ball that is still on it, %.0f m out" % -along)
		await _put_ball(_at("StartPad", 0.0, 3.0) + Vector3.UP * 0.8)
		await _wait(200)
		_check(bridge.openness == 0.0, "and goes up once it's gone")
	var gate: Portcullis = _level.get_node("Stage/GateB")
	var other: PressurePlate = _level.get_node("Stage/PlateB")
	await _put_ball(_at("PlateB", 0.0) + Vector3.UP * 0.8)
	await _wait(80)
	await _put_ball(_level.get_node("Stage").global_transform * gate._rest.origin + Vector3.UP * 0.8)
	await _wait(5)
	other.time_left = 0.02
	await _wait(200)
	_check(gate.openness > 0.9 and not gate.is_passed, "a gate waits for the ball under it")
	await _put_ball(_at("Ward", 0.0, 24.0) + Vector3.UP * 0.8)
	await _wait(200)
	_check(gate.openness == 0.0, "and closes behind it")
	await _close()


func _is_solid(from: Vector3, to: Vector3) -> bool:
	return not _level.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, StagePiece.STAGE_LAYER)).is_empty()


func _wait(frames: int) -> void:
	for _i in frames:
		await physics_frame


func _test_hidden() -> void:
	print("  -- the shard's hiding place")
	await _open(false)
	var shard: Vector3 = (_level.get_node("StarShard") as Node3D).global_position
	for piece: String in ["StartPad", "Ward", "Passage", "RampA", "PadA", "Court", "Spur", "PassageB", "RampB", "PadE", "Isle", "PadG", "RampC", "CornerC", "RampD", "CornerD", "PadH", "KeepHall"]:
		var floor_piece: Node3D = _level.get_node("Stage/" + piece)
		var is_hidden: bool = true
		for across: float in [-0.4, 0.0, 0.4]:
			for along: float in [0.1, 0.5, 0.9]:
				for height: float in [0.5, 3.3]:
					var from: Vector3 = floor_piece.to_global(Vector3(across * float(floor_piece.get("width")), height, -along * float(floor_piece.get("length"))))
					var up: float = tan(deg_to_rad(float(floor_piece.get("angle_degrees")))) if floor_piece is Slope else 0.0
					from.y += up * along * float(floor_piece.get("length"))
					var sight := PhysicsRayQueryParameters3D.create(from, shard, StagePiece.STAGE_LAYER)
					if _level.get_world_3d().direct_space_state.intersect_ray(sight).is_empty():
						is_hidden = false
						print("       seen from %s" % from)
		_check(is_hidden, "no shard to be seen from %s" % piece)
	await _close()


## Pip leaves each part at speed, tilting all the way toward a later one with the
## wind at the best moment. Landing on the way is fine, but not a whole part on.
func _test_flying() -> void:
	print("  -- Pip flying")
	var progress: PlayerProgress = root.get_node(^"GameProgress")
	var chosen: String = progress.selected_character
	progress.selected_character = "pip"
	await _open(true)
	var goal: Vector3 = (_level.get_node("Goal") as Node3D).global_position
	for i in PARTS.size():
		var furthest: int = i
		var nearest_goal: float = INF
		for target: int in range(i + 1, PARTS.size() + 1):
			var to: Vector3 = goal if target == PARTS.size() else _at(PARTS[target], 0.0, 5.0)
			for delay: float in [0.0, 0.4]:
				var landed: Vector3 = await _fly(_at(PARTS[i], 0.0, 5.0), to, delay)
				if OS.get_cmdline_user_args().has("log"):
					print("       %s to %d: %s" % [PARTS[i], target, landed - _at(PARTS[i], 0.0, 5.0)])
				if landed == Vector3.INF:
					continue
				nearest_goal = minf(nearest_goal, _flat_distance(landed, goal))
				for part: int in range(furthest + 1, PARTS.size()):
					if _is_on(PARTS[part], landed):
						furthest = part
		_check(furthest <= i + 1, "from %s he gets no further than %s" % [PARTS[i], PARTS[furthest]])
		if i < PARTS.size() - 1:
			_check(nearest_goal > 15.0, "and nowhere near the goal")
	progress.selected_character = chosen
	await _close()


func _is_on(part: String, place: Vector3) -> bool:
	var on_part: Vector3 = (_level.get_node("Stage/" + part) as Node3D).to_local(place)
	return absf(on_part.y) < 3.0 and absf(on_part.x) < 12.0 and on_part.z < 0.5 and on_part.z > -float(_level.get_node("Stage/" + part).get(&"length")) - 0.5


## Where the ball comes down on the stage, or INF if it falls out.
func _fly(from: Vector3, to: Vector3, delay: float) -> Vector3:
	var ball: Ball = _level.ball
	var way: Vector3 = ((to - from) * Vector3(1.0, 0.0, 1.0)).normalized()
	var power: CharacterPower = (ball.get_node("Handling") as CharacterHandling).power
	_level.tilt_controller.input_enabled = false
	ball.reset_to(Transform3D(Basis.IDENTITY, from + Vector3.UP * 0.7))
	await ball.teleported
	_press(false)
	power.reset()
	ball.linear_velocity = way * 14.0 + Vector3.UP * 1.0
	for i in 400:
		if i == int(delay * 60.0) + 2:
			_press(true)
		ball.set_gravity_direction(Vector3.DOWN.rotated(Vector3.UP.cross(way).normalized(), -deg_to_rad(23.0)))
		await physics_frame
		if ball.global_position.y < from.y - 3.0:
			break
		if i > 60 + int(delay * 60.0) and ball.is_on_ground():
			_press(false)
			return ball.global_position + Vector3.DOWN * ball.ball_radius
	_press(false)
	return Vector3.INF


func _press(pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = &"power"
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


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
		_check("golden plates" in _level.intro_dialogue.pages[1], "the intro explains the plates")
	_level.intro_dialogue = null
	_level.time_attack_dialogue = null
	root.add_child(_level)
	for _i in 200:
		if _level.state == Level.State.PLAYING:
			break
		await physics_frame
	_bot = StageBot.new(_level, self)
	_bot.speed = 6.5 if time_attack else 5.0


func _close() -> void:
	(root.get_node(^"GameProgress") as PlayerProgress).is_time_attack = false
	_level.free()
	for _i in 10:
		await process_frame  # let sounds finish releasing


func _put_ball(at: Vector3) -> void:
	_level.ball.reset_to(Transform3D(Basis.IDENTITY, at))
	await _level.ball.teleported


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return ((a - b) * Vector3(1.0, 0.0, 1.0)).length()


## A place on a piece: how far to the right of its start, and how far along it.
func _at(piece: String, right: float, along: float = 0.0) -> Vector3:
	return (_level.get_node("Stage/" + piece) as Node3D).global_transform * Vector3(right, 0.0, -along)


## Where a coin is, or the given place if there are none.
func _coin(number: int, otherwise: Vector3) -> Vector3:
	var coin := _level.get_node("Coins").find_child("Coin%d" % number, true, false) as Node3D
	return coin.global_position if coin != null and not coin.is_queued_for_deletion() else otherwise


func _through(point: Vector3) -> void:
	await _bot.dash(point, _bot.speed)


func _missed_coins() -> String:
	var missed: Array[Node] = _level.get_node("Coins").find_children("Coin*", "Area3D", true, false).filter(func(c: Node) -> bool:
		return c is Coin and not (c as Coin).is_collected)
	return "" if missed.is_empty() else " (missing %s)" % [missed.map(func(c: Node) -> StringName: return c.name)]


func _note(where: String) -> void:
	print("       %s at %.1f s" % [where, _level.level_timer.elapsed_time])


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
