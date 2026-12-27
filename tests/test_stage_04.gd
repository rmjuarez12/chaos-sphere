extends SceneTree
## Headless check for stage 4: fast, precise, a climb, then fast again, with a gate and
## a checkpoint between the parts, and pendulums to time. A bot clears it without
## falling: once plainly, once with the shard from behind the tower. The pendulums
## push but don't hurt, the shard can't be seen from the way, and Pip can't fly far.
## Run: godot --headless --path . --script res://tests/test_stage_04.gd

const StageBot := preload("res://tests/stage_bot.gd")
const STAGE_PATH := "res://scenes/levels/stage_04.tscn"
## The way from the climb to the goal lies on this line.
const LANE: float = 54.4

var _failures: int = 0
var _top_speed: float = 0.0


func _initialize() -> void:
	await StageBot.choose_character(self)
	await process_frame
	var only: PackedStringArray = OS.get_cmdline_user_args()
	var tests: Dictionary[String, Callable] = {
		"main": _play.bind(false), "shard": _play.bind(true), "pendulums": _test_pendulums,
		"hidden": _test_hidden, "fly": _test_flying,
	}
	var chosen: Array = tests.keys().filter(func(n: String) -> bool: return only.has(n))
	for test: String in tests.keys() if chosen.is_empty() else chosen:
		print("  -- %s" % test)
		await tests[test].call()
	(root.get_node(^"GameProgress") as PlayerProgress).clear()
	for _i in 10:
		await process_frame  # let sounds finish releasing before quitting
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _open() -> Level:
	var level: Level = load(STAGE_PATH).instantiate()
	level.next_level_path = ""  # stay in this stage
	level.start_sequence = null  # no opening shot (see test_start_sequence.gd)
	level.results_screen = null  # carry on by itself after a clear
	root.add_child(level)
	for _i in 10:
		await physics_frame
	return level


func _play(with_shard: bool) -> void:
	var level: Level = await _open()
	_check(level.has_shard() and level.get_coins_total() == 10, "10 coins and a shard")
	var track: Callable = _track_speed.bind(level.ball)
	physics_frame.connect(track)

	var bot := StageBot.new(level, self)
	var coins: Array[Vector3] = []
	for section: Node in level.get_node("Coins").get_children():
		for coin: Node in section.get_children():
			coins.append((coin as Node3D).global_position)
	var stage: Node = level.get_node("Stage")
	var gate_1: SectionGate = stage.get_node("Gate1")
	var gate_2: SectionGate = stage.get_node("Gate2")
	var gate_3: SectionGate = stage.get_node("Gate3")
	var slider: Node3D = stage.get_node("CrossSlider")
	var lift_1: Node3D = stage.get_node("Elevator1")
	var lift_2: Node3D = stage.get_node("Elevator2")
	var x_1: float = lift_1.global_position.x
	var lift_1_low := Vector3(x_1, -9.454, lift_1.global_position.z)
	var lift_2_low := Vector3(LANE, -4.454, lift_2.global_position.z)

	# Fast: drop and jump. The gate is shut until the coin near the front of the
	# landing pad, which a fast jump flies over, is picked up too.
	await bot.dash(Vector3(0.0, 0.0, -17.0), 25.0)
	await bot.dash(Vector3(-0.5, 0.0, -42.0), 25.0)
	await bot.go(coins[1])
	_check(not gate_1.is_open, "first gate shut with a coin missing")
	await bot.go(Vector3(-1.5, 0.0, -56.0))
	await bot.go(coins[0])
	_check(gate_1.is_open, "going back for it opens the gate")
	await bot.go(Vector3(-1.5, 0.0, -56.0))
	await bot.go(Vector3(0.0, 0.0, -59.4))
	# Precise: pendulums over the hall and the thin bridge, rocking platform, slider.
	bot.speed = 3.5
	await _pass(level, bot, "HallPendulum", Vector3(12.0, 0.0, -59.4), Vector3(16.5, 0.0, -59.4))
	await _pass(level, bot, "BridgePendulum1", Vector3(18.1, 0.0, -59.4), coins[2])
	await _pass(level, bot, "BridgePendulum2", coins[2], Vector3(26.0, 0.0, -59.4))
	await bot.go(coins[3])
	await bot.go(Vector3(32.8, 0.0, -59.4))
	await bot.wait_for(slider, Vector3(36.2, -9.454, -61.4), Vector3(32.8, 0.0, -59.4))
	await bot.wait_at(Vector3(32.8, 0.0, -59.4), func() -> bool: return slider.global_position.z > -60.6)
	bot.speed = 5.0
	await bot.go(Vector3(36.0, 0.0, -59.0))
	await bot.ride(slider, func() -> bool: return level.coins_collected == 5, Vector3(0.0, 0.0, 1.0))
	await bot.go(Vector3(40.5, 0.0, -57.5))
	_check(gate_2.is_open, "second gate opens")
	# Climb.
	await bot.go(Vector3(x_1, 0.0, -59.4))
	await bot.wait_for(lift_1, lift_1_low, Vector3(x_1, 0.0, -56.9))
	await bot.ride(lift_1, func() -> bool: return lift_1.global_position.y > -4.5)
	await bot.go(Vector3(LANE - 0.4, 0.0, -53.3))
	await bot.wait_for(lift_2, lift_2_low, Vector3(LANE, 0.0, -54.8))
	await bot.ride(lift_2, func() -> bool: return lift_2.global_position.y > 0.5)
	await bot.go(Vector3(LANE, 0.0, -70.3))
	_check(gate_3.is_open and level.coins_collected == 7, "third gate opens at the top (%d coins)" % level.coins_collected)
	if with_shard:
		await _fetch_shard(level, bot)
		await bot.go(Vector3(LANE, 0.0, -72.8))
	else:
		# Roll off the far side on purpose: back at the last checkpoint, coins kept.
		var checkpoint: Node3D = stage.get_node("Checkpoint3")
		level.ball.reset_to(Transform3D(Basis.IDENTITY, Vector3(LANE - 12.0, 0.0, -72.8)))
		await level.ball_respawned
		_check(level.ball.global_position.distance_to(checkpoint.global_position) < 1.5
			and level.coins_collected == 7 and level.health == 75, "a fall respawns at the top, coins kept")
		bot.falls = 0
	# Fast: the long drop and the second jump, then two pendulums over the tightrope.
	await bot.dash(Vector3(LANE, 0.0, -77.3), 8.0)
	await bot.dash(Vector3(LANE + 2.0, 0.0, -92.8), 14.0)
	await bot.dash(Vector3(LANE - 0.4, 0.0, -106.8), 25.0)
	await bot.dash(Vector3(LANE, 0.0, -120.8), 25.0)
	await bot.go(coins[7])
	await _pass(level, bot, "LandingPendulum", Vector3(LANE, 0.0, -138.3), Vector3(LANE, 0.0, -142.8))
	await bot.go(coins[8])
	bot.speed = 4.0
	await bot.go(Vector3(LANE, 0.0, -146.0))
	await _pass(level, bot, "RopePendulum1", Vector3(LANE, 0.0, -152.8), coins[9])
	await _pass(level, bot, "RopePendulum2", Vector3(LANE, 0.0, -160.0), Vector3(LANE, 0.0, -165.0))
	await bot.go((level.get_node("Goal") as Node3D).global_position + Vector3(0.0, 0.0, -1.0))
	bot.release()
	physics_frame.disconnect(track)
	_check(bot.falls == 0, "bot never falls out by itself")
	_check(level.coins_collected == 10 and bot.completed == 1,
		"bot collects all coins and clears the stage (%d coins)" % level.coins_collected)
	if with_shard:
		_check(level.is_shard_obtained(), "shard secured")
	print("       cleared with %.1f s of %.0f s left, top speed %.0f m/s"
		% [level.level_timer.time_remaining, level.level_timer.time_limit, _top_speed])
	level.free()


## Waits in front of a pendulum until it leaves the way free for long enough, then goes.
func _pass(level: Level, bot: StageBot, pendulum_name: String, from: Vector3, to: Vector3) -> void:
	var pendulum: ClockPendulum = level.get_node("Stage/" + pendulum_name)
	await bot.go(from)
	await bot.wait_at(from, func() -> bool:
		for i in 16:
			if absf(pendulum.get_offset(0.3 + i * 0.075)) < 1.5:
				return false
		return true)
	await bot.go(to)


## Along the narrow way with its two pendulums, around the tower and back.
func _fetch_shard(level: Level, bot: StageBot) -> void:
	var before: float = level.level_timer.time_remaining
	bot.speed = 3.0
	var walkway: NarrowBridge = level.get_node("Stage/ShardBridge")
	var arc: Array[Vector3] = [walkway.global_position + Vector3(-2.0, 0.0, 0.0)]
	for i in range(1, 9):
		arc.append(walkway.to_global(walkway._centre_line_transform(walkway.length * i / 8.0).origin))
	for point: Vector3 in arc:
		await bot.go(point)
	var x: float = 65.766
	var spots: Array[Vector3] = [Vector3(x, 0.0, -65.0), Vector3(x, 0.0, -61.1), Vector3(x, 0.0, -56.2)]
	var corner := Vector3(75.7, 0.0, -56.1)
	await _pass(level, bot, "SidePendulum1", spots[0], spots[1])
	await _pass(level, bot, "SidePendulum2", spots[1], spots[2])
	await bot.go(corner)
	await bot.go((level.get_node("StarShard") as Node3D).global_position)
	_check(level.shard_held, "the shard behind the tower")
	await bot.go(corner)
	await _pass(level, bot, "SidePendulum2", Vector3(x, 0.0, -57.1), spots[1])
	await _pass(level, bot, "SidePendulum1", spots[1], spots[0])
	arc.reverse()
	for point: Vector3 in arc:
		await bot.go(point)
	bot.speed = 5.0
	print("       %.1f s there and back" % (before - level.level_timer.time_remaining))


## Being hit costs no HP, and in the hall, where the first one hangs, nobody falls.
func _test_pendulums() -> void:
	var level: Level = await _open()
	var stage: Node = level.get_node("Stage")
	var falls: Array[int] = [0]
	level.ball_respawned.connect(func(_a: Variant = null) -> void: falls[0] += 1)
	for spot: float in [-1.0, 0.0, 1.0]:
		var pendulum: ClockPendulum = stage.get_node("HallPendulum")
		level.ball.reset_to(Transform3D(Basis.IDENTITY, pendulum.to_global(Vector3(spot, 0.6, 0.0))))
		await level.ball.teleported
		var fastest: float = 0.0
		for _i in 360:
			await physics_frame
			fastest = maxf(fastest, level.ball.linear_velocity.length())
		_check(fastest > 1.0 and fastest < 20.0, "pushed aside in the hall (%.1f m/s)" % fastest)
	_check(falls[0] == 0 and level.health == level.max_health, "no fall and no HP lost there")
	level.ball.reset_to(Transform3D(Basis.IDENTITY, (stage.get_node("BridgePendulum1") as Node3D).to_global(Vector3(0.0, 0.6, 0.0))))
	await level.ball.teleported
	for _i in 300:
		await physics_frame
		if level.health < level.max_health:
			break
	_check(level.health < level.max_health, "on the thin bridge it pushes the ball off")
	level.free()


## The camera is a few metres behind the ball and above it.
func _test_hidden() -> void:
	var level: Level = await _open()
	var shard: Vector3 = (level.get_node("StarShard") as Node3D).global_position
	for from: Vector3 in [Vector3(0.0, 3.8, 6.0), Vector3(0.0, -5.0, -45.0), Vector3(9.0, -5.4, -59.4), Vector3(26.0, -5.4, -59.4),
			Vector3(42.0, -5.4, -59.4), Vector3(47.0, -5.4, -60.0), Vector3(49.3, -4.0, -58.0), Vector3(49.3, 0.0, -57.0), Vector3(LANE, 0.0, -50.0),
			Vector3(LANE, 4.6, -56.0), Vector3(LANE, 4.6, -66.0), Vector3(58.0, 4.6, -72.0), Vector3(52.0, 4.6, -74.0), Vector3(LANE, -1.0, -90.0)] as Array[Vector3]:
		var sight := PhysicsRayQueryParameters3D.create(from, shard, StagePiece.STAGE_LAYER)
		_check(not level.get_world_3d().direct_space_state.intersect_ray(sight).is_empty(), "no shard to be seen from %s" % from)
	level.free()


## How far Pip gets through the air: not past the climb from the first part, and not
## past the last gatehouse from the climb or the jump.
func _test_flying() -> void:
	var progress: PlayerProgress = root.get_node(^"GameProgress")
	var chosen: String = progress.selected_character
	progress.selected_character = "pip"
	var level: Level = await _open()
	var bot := StageBot.new(level, self)
	var not_far := func(at: Vector3) -> bool: return at.x > 18.5
	var not_past := func(at: Vector3) -> bool: return at.z < -145.0
	for way: Array in [
			[Vector3(3.0, 0.0, 0.0), Vector3(14.0, 0.0, -59.0), not_far], [Vector3(3.0, 0.0, 0.0), Vector3(30.0, 0.0, -59.0), not_far],
			[Vector3(3.0, 0.0, 0.0), Vector3(45.0, 0.0, -59.0), not_far], [Vector3(3.0, -5.5, -19.0), Vector3(30.0, 0.0, -59.0), not_far],
			[Vector3(3.0, -5.5, -19.0), Vector3(45.0, 0.0, -59.0), not_far], [Vector3(3.0, -8.9, -34.0), Vector3(30.0, 0.0, -59.0), not_far],
			[Vector3(3.0, 0.0, 0.0), Vector3(LANE, 0.0, -100.0), not_far],
			[Vector3(LANE, 0.8, -74.0), Vector3(LANE, 0.0, -160.0), not_past], [Vector3(50.5, 0.8, -74.0), Vector3(LANE, 0.0, -170.0), not_past],
			[Vector3(LANE, -10.8, -120.5), Vector3(LANE, 0.0, -170.0), not_past]]:
		for aside: float in [-5.0, 0.0, 5.0]:
			for delay: float in [0.0, 0.3]:
				var landed: Vector3 = await bot.fly(way[0], (way[1] as Vector3) + Vector3(aside, 0.0, 0.0), delay)
				if landed != Vector3.INF and (way[2] as Callable).call(landed):
					_check(false, "from %s to %s, %.0f aside, he lands at %s" % [way[0], way[1], aside, landed])
	_check(_failures == 0, "Pip can't fly past whole sections")
	progress.selected_character = chosen
	level.free()


func _track_speed(ball: Ball) -> void:
	_top_speed = maxf(_top_speed, ball.linear_velocity.length())


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
