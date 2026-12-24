extends SceneTree
## Headless check for World 3's second stage: up through a cavern on geysers and
## moving platforms. A bot clears it three times without falling into the lava or
## getting hurt: with every coin, by way of the shard, and in Time Attack over
## the narrow beams. Also checks the ways back for a coin left behind.
## Run: godot --headless --path . --script res://tests/test_volcano_02.gd
## Add "-- coins", "-- shard", "-- time" or "-- back" to play just one of them.

const StageBot := preload("res://tests/stage_bot.gd")
const STAGE_PATH := "res://scenes/levels/volcano_02.tscn"

enum Way { COINS, SHARD, TIME_ATTACK }

var _failures: int = 0
var _level: Level
var _bot: StageBot


func _initialize() -> void:
	await StageBot.choose_character(self)
	await process_frame
	var only: PackedStringArray = OS.get_cmdline_user_args()
	var names: Array[String] = ["coins", "shard", "time"]
	var chosen: Array[String] = names.filter(func(n: String) -> bool: return only.has(n))
	var plays_all: bool = chosen.is_empty() and not only.has("back")
	for way: String in names if plays_all else chosen:
		await _play(names.find(way) as Way)
	if plays_all or only.has("back"):
		await _test_way_back()
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _play(way: Way) -> void:
	print("  -- %s" % ["every coin", "with the shard", "Time Attack"][way])
	var is_time_attack: bool = way == Way.TIME_ATTACK
	await _open(is_time_attack)
	if is_time_attack:
		_check(_level.get_coins_total() == 0 and not _level.has_shard(), "no coins or shard")
	else:
		var gate: SectionGate = _level.get_node("Stage/Gate")
		_check(_level.get_coins_total() == 15 and _level.has_shard(), "15 coins and a shard")
		_check(not gate.is_open and gate.section.get_child_count() == 8 and (_level.get_node("Stage/Checkpoint") as Checkpoint).is_locked, "8 coins open the gate before the checkpoint")
	await _to_the_gate(is_time_attack)
	_note("gate")
	if not is_time_attack:
		_check((_level.get_node("Stage/Gate") as SectionGate).is_open, "the gate opens")
	await _to_the_top(way)
	_bot.release()
	_note("goal")
	_check(_bot.falls == 0, "bot never falls out")
	_check(_level.damage_taken == 0, "or gets hurt (%d damage)" % _level.damage_taken)
	_check(_bot.completed == 1 and _level.coins_collected == _level.get_coins_total(), "bot clears the stage (%d coins)%s" % [_level.coins_collected, _missed_coins()])
	if way == Way.SHARD:
		_check(_level.is_shard_obtained(), "shard secured")
	if not is_time_attack:
		var timer: LevelTimer = _level.level_timer
		_check(timer.time_remaining > timer.time_limit * 0.4, "with time to spare (%.0f of %.0f s)" % [timer.time_remaining, timer.time_limit])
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
		_check("geyser" in _level.intro_dialogue.pages[0], "the intro explains geysers")
	_level.intro_dialogue = null
	root.add_child(_level)
	for _i in 200:
		if _level.state == Level.State.PLAYING:
			break
		await physics_frame
	_bot = StageBot.new(_level, self)
	_bot.speed = 6.0 if time_attack else 5.0
	for jet: Node in _level.find_children("Jet*", "Area3D", true, false):
		(jet as FireJet).burned.connect(func(_b: Ball) -> void: print("       burned by %s" % jet.name))


func _close() -> void:
	(root.get_node(^"GameProgress") as PlayerProgress).is_time_attack = false
	_level.free()
	for _i in 10:
		await process_frame  # let sounds finish releasing


func _to_the_gate(is_time_attack: bool) -> void:
	await _visit(1)
	await _visit(2)
	await _ride_geyser("GeyserA", "FloorOne")
	if is_time_attack:
		await _cross("BeamA", Vector3.RIGHT)
		await _bot.go(_at("GeyserB", Vector3(-4.0, 0.0, 0.0)))
	else:
		await _visit(3)
		await _ride_raft("RaftA", Vector3(-3.7, 0.0, 0.0), Vector3(3.6, 0.0, 0.0))
		await _bot.go(_at("JetA", Vector3(-0.6, 0.0, 3.6)))
		await _visit(5)
		await _bot.go(_at("JetA", Vector3(2.4, 0.0, 2.8)))
		await _bot.go(_at("JetA", Vector3(2.4, 0.0, -2.6)))
		await _visit(6)
	await _ride_geyser("GeyserB", "FloorThree")
	if not is_time_attack:
		await _bot.go(_at("BumperA", Vector3(-3.0, 0.0, 0.0)))
		await _bot.go(_at("BumperA", Vector3(-1.5, 0.0, -3.7)))
		await _visit(7)
		await _bot.go(_at("BumperA", Vector3(-1.5, 0.0, -3.7)))
		await _bot.go(_at("BumperA", Vector3(-3.0, 0.0, 0.0)))
		await _visit(8)
	await _bot.go(_at("GatePad", Vector3(5.5, 0.0, -3.5)))


func _to_the_top(way: Way) -> void:
	var is_time_attack: bool = way == Way.TIME_ATTACK
	await _bot.go(_at("GatePad", Vector3(0.0, 0.0, -3.5)))
	if is_time_attack:
		await _cross("BeamB", Vector3.LEFT)
	else:
		await _ride_raft("RaftB", Vector3(3.7, 0.0, 0.0), Vector3(-3.4, 0.0, 0.0))
	_note("fourth floor")
	if not is_time_attack:
		await _bot.go(_at("JetC", Vector3(2.4, 0.0, -3.0)))
		await _visit(10)
		await _bot.go(_at("JetC", Vector3(2.4, 0.0, -3.0)))
	else:
		await _bot.go(_at("JetC", Vector3(2.4, 0.0, -1.0)))
	await _bot.go(_at("JetC", Vector3(2.4, 0.0, 2.6)))
	await _visit(11)
	if way == Way.SHARD:
		await _bot.go(_at("JetC", Vector3(2.4, 0.0, 2.6)))
		await _bot.go(_at("JetC", Vector3(2.4, 0.0, -3.0)))
		await _bot.go(_at("FloorFour", Vector3(-4.2, 0.0, -10.4)))
		await _bot.dash(_at("FloorFour", Vector3(-6.0, 0.0, -9.2)), 4.0)
		await _bot.wait_at(_at("GeyserD", Vector3(0.0, 0.0, -3.0)), func() -> bool: return _level.ball.is_on_ground())
		await _ride_geyser("GeyserD", "ShardLedge")
		await _bot.go((_level.get_node("StarShard") as Node3D).global_position)
		_check(_level.shard_held, "the big geyser leads to the shard")
		await _bot.go(_at("ShardBridge", Vector3(-2.0, 0.0, -0.8)))
		await _bot.go(_at("ShardBridge", Vector3(2.2, 0.0, -0.8)))
		await _bot.go(_at("JetE", Vector3(2.4, 0.0, -2.8)))
		await _bot.go(_at("JetE", Vector3(2.4, 0.0, 2.8)))
	else:
		await _ride_geyser("GeyserC", "FloorFive")
	if not is_time_attack:
		if way == Way.COINS:
			await _bot.go(_at("JetE", Vector3(2.4, 0.0, 0.0)))
		await _bot.go(_at("JetE", Vector3(1.0, 0.0, 3.0)))
		await _visit(12)
		await _bot.go(_at("JetE", Vector3(2.4, 0.0, 2.8)))
		await _bot.go(_at("JetE", Vector3(2.4, 0.0, -3.0)))
		await _visit(13)
		await _bot.go(_at("JetE", Vector3(2.4, 0.0, -3.0)))
	await _bot.go(_at("JetE", Vector3(2.4, 0.0, 2.8)))
	await _bot.go(_at("JetF", Vector3(1.0, 0.0, 2.6)))
	await _ride_geyser("GeyserE", "Summit")
	await _visit(14)
	await _visit(15)
	var goal: Vector3 = (_level.get_node("Goal") as Node3D).global_position
	await _bot.go(goal + Vector3(-2.5, 0.0, 0.0))
	await _bot.go(goal)


## Every coin left behind can still be reached: down again, floor by floor.
func _test_way_back() -> void:
	print("  -- the ways back")
	await _open(false)
	var from_above: Dictionary[String, Array] = {
		"Summit": [Vector3(-4.0, 0.8, -6.0), Vector3(-7.7, 0.0, -6.0), "LastPad"],
		"FloorFive": [Vector3(0.0, 0.8, -8.0), Vector3(0.0, 0.0, -12.6), "FloorFour"],
		"FloorThree": [Vector3(0.5, 0.8, -2.0), Vector3(0.5, 0.0, 2.2), "FloorTwo"],
		"FloorOne": [Vector3(0.0, 0.8, -2.0), Vector3(0.0, 0.0, 2.2), "StartPad"],
	}
	for floor_name: String in from_above:
		var step: Array = from_above[floor_name]
		await _put_ball(_at(floor_name, step[0]))
		await _bot.dash(_at(floor_name, step[1]), 3.0)
		var spot: Vector3 = _level.ball.global_position
		await _bot.wait_at(spot, func() -> bool: return _is_on(step[2]))
		_check(_bot.falls == 0 and _is_on(step[2]), "from %s down to %s" % [floor_name, step[2]])
	await _put_ball(_at("FloorFour", Vector3(3.2, 0.8, -9.6)))
	await _ride_raft("RaftB", Vector3(-3.4, 0.0, 0.0), Vector3(3.7, 0.0, 0.0), true)
	_check(_bot.falls == 0 and _is_on("GatePad"), "and on the raft")
	_bot.release()
	await _close()


func _put_ball(at: Vector3) -> void:
	_level.ball.reset_to(Transform3D(Basis.IDENTITY, at))
	await _level.ball.teleported


## Waits on the spring until it has thrown the ball onto the floor above.
func _ride_geyser(geyser: String, floor_name: String) -> void:
	await _bot.wait_at(_at(geyser, Vector3.ZERO), func() -> bool: return _level.ball.linear_velocity.y > 10.0)
	_bot.release()
	for _i in 180:
		if _is_on(floor_name) and _level.ball.is_on_ground():
			return
		await physics_frame
	_check(false, "%s throws the ball onto %s (at %s)" % [geyser, floor_name, _level.ball.global_position])


## Boards the platform at its near end and leaves it at the far one.
func _ride_raft(raft: String, near: Vector3, far: Vector3, from_far_end: bool = false) -> void:
	var platform: OscillatingPlatform = _level.get_node("Stage/" + raft)
	var start: Vector3 = (_level.get_node("Stage") as Node3D).to_global(platform.rest_transform.origin)
	var end: Vector3 = start + platform.travel_offset
	if from_far_end:
		var other: Vector3 = start
		start = end
		end = other
	await _bot.wait_for(platform, start, start + near)
	await _bot.ride(platform, func() -> bool: return platform.global_position.distance_to(end) < 0.05)
	await _bot.go(end + far)


## Lines up with a narrow beam and rolls over it.
func _cross(beam: String, way: Vector3) -> void:
	await _bot.settle(_at(beam, -way * 1.6))
	await _bot.go(_at(beam, way * 13.2))


## Rolls through a coin, if there are any.
func _visit(number: int) -> void:
	var coin := _level.get_node("Coins").find_child("Coin%d" % number, true, false) as Coin
	if coin == null or coin.is_queued_for_deletion() or coin.is_collected:
		return
	await _bot.wait_at(coin.global_position, func() -> bool: return coin.is_collected)


func _is_on(floor_name: String) -> bool:
	var piece: NarrowBridge = _level.get_node("Stage/" + floor_name)
	var local: Vector3 = piece.to_local(_level.ball.global_position)
	return absf(local.x) < piece.width * 0.5 and local.z < 0.0 and local.z > -piece.length and local.y > 0.0 and local.y < 1.2


func _missed_coins() -> String:
	var missed: Array[Node] = _level.get_node("Coins").find_children("Coin*", "Area3D", true, false).filter(func(c: Node) -> bool:
		return c is Coin and not (c as Coin).is_collected)
	return "" if missed.is_empty() else " (missing %s)" % [missed.map(func(c: Node) -> StringName: return c.name)]


func _at(piece: String, offset: Vector3) -> Vector3:
	return (_level.get_node("Stage/" + piece) as Node3D).global_position + offset


func _note(where: String) -> void:
	print("       %s at %.1f s" % [where, _level.level_timer.elapsed_time])


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
