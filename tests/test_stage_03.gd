extends SceneTree
## Headless check for stage 3: bumpers, seesaw and speed. A bot clears it without
## falling: flat out, and with the shard from behind the tower. A coin that was missed
## can still be fetched from the gate, the jump works from a standstill at the
## checkpoint, the shard can't be seen from the way, and Pip can't fly past a gatehouse.
## Run: godot --headless --path . --script res://tests/test_stage_03.gd

const StageBot := preload("res://tests/stage_bot.gd")
const STAGE_PATH := "res://scenes/levels/stage_03.tscn"

var _failures: int = 0
var _top_speed: float = 0.0
var _speed_after_message: float = -1.0


func _initialize() -> void:
	await StageBot.choose_character(self)
	await process_frame
	var only: PackedStringArray = OS.get_cmdline_user_args()
	var tests: Dictionary[String, Callable] = {
		"main": _play.bind(false), "shard": _play.bind(true), "back": _test_way_back,
		"checkpoint": _test_checkpoint, "hidden": _test_hidden, "fly": _test_flying,
	}
	var chosen: Array = tests.keys().filter(func(n: String) -> bool: return only.has(n))
	for test: String in tests.keys() if chosen.is_empty() else chosen:
		print("  -- %s" % test)
		await tests[test].call()
	for _i in 10:
		await process_frame  # let sounds finish releasing before quitting
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _open(with_message: bool = false) -> Level:
	var level: Level = load(STAGE_PATH).instantiate()
	_check(ResourceLoader.exists(level.next_level_path), "leads on to the next stage")
	level.next_level_path = ""  # stay in this stage
	level.start_sequence = null  # no opening shot (see test_start_sequence.gd)
	level.results_screen = null  # carry on by itself after a clear
	_check(level.checkpoint_dialogue != null, "the first checkpoint comes with a message")
	if not with_message:
		level.checkpoint_dialogue = null
	root.add_child(level)
	for _i in 10:
		await physics_frame
	return level


func _play(with_shard: bool) -> void:
	var level: Level = await _open(not with_shard)
	_check(level.has_shard() and level.get_coins_total() == 7, "7 coins and a shard")
	var track: Callable = _track_speed.bind(level.ball)
	physics_frame.connect(track)
	var gate: SectionGate = level.get_node("Stage/Gate1")
	var bot := StageBot.new(level, self)
	await _grab(bot, level, 0, 20.0)
	await bot.dash(Vector3(-0.5, 0.0, -30.0), 11.0)
	await bot.dash(Vector3(-0.4, 0.0, -37.0), 8.0)
	await _grab(bot, level, 1, 7.0)
	_check(not gate.is_open, "the gate is closed with a coin missing")
	await _grab(bot, level, 2, 7.0)
	_check(gate.is_open, "three coins open the gate")
	if with_shard:
		await _get_shard(level, bot)
		await bot.go(_coin(level, 3).global_position)  # too close to take at speed
	else:
		var close: Callable = _close_message.bind(level)
		physics_frame.connect(close)
		await bot.dash(Vector3(-2.0, 0.0, -56.0), 15.0)
		physics_frame.disconnect(close)
		_check(_speed_after_message > 3.0, "the checkpoint's message comes up, and the ball keeps its speed (%.0f m/s)" % _speed_after_message)
		await bot.dash(Vector3(-2.0, 0.0, -75.0), 30.0)
	_check((level.get_node("Stage/Checkpoint1") as Checkpoint).is_reached, "checkpoint reached")
	await _finish(level, bot)
	physics_frame.disconnect(track)
	_check(bot.falls == 0, "bot never falls out")
	if with_shard:
		_check(level.is_shard_obtained(), "shard secured")
	print("       cleared with %.1f s of %.0f s left, top speed %.0f m/s"
		% [level.level_timer.time_remaining, level.level_timer.time_limit, _top_speed])
	level.free()


## Over the steep ramp, then around the tower and down to the landing.
func _get_shard(level: Level, bot: StageBot) -> void:
	var shard: StarShard = level.get_node("StarShard")
	await bot.dash(Vector3(4.5, 0.0, -56.0), 9.0)
	await bot.dash(Vector3(4.5, 0.0, -75.0), 30.0)
	await bot.go(Vector3(4.5, 0.0, -84.5))
	_check(level.ball.global_position.y > -10.3, "the steep ramp reaches the ledge")
	var before: float = level.level_timer.time_remaining
	bot.speed = 4.0
	for point: Vector3 in [Vector3(4.8, 0.0, -83.05), Vector3(20.5, 0.0, -83.1), shard.global_position] as Array[Vector3]:
		await bot.go(point)
	_check(shard.is_collected and level.shard_held, "the shard behind the tower")
	for point: Vector3 in [Vector3(20.5, 0.0, -95.2), Vector3(4.0, 0.0, -95.2), Vector3(0.0, 0.0, -94.8)] as Array[Vector3]:
		await bot.go(point)
	bot.speed = 5.0
	print("       %.1f s around the tower" % (before - level.level_timer.time_remaining))


## From the landing to the goal.
func _finish(level: Level, bot: StageBot) -> void:
	await _grab(bot, level, 3, 10.0)
	await _grab(bot, level, 4, 8.0)
	await bot.dash(Vector3(-1.5, 0.0, -108.0), 8.0)
	await _grab(bot, level, 5, 12.0)
	await _grab(bot, level, 6, 12.0)
	await bot.dash(Vector3(-2.0, 0.0, -134.0), 20.0)
	await bot.go(Vector3(-2.0, 0.0, -145.0))
	bot.release()
	_check(level.coins_collected == 7 and bot.completed == 1,
		"bot collects all coins and clears the stage (%d coins)" % level.coins_collected)


## Who rushes past the first coin has to get back up to it. The shard can be
## fetched from the landing as well.
func _test_way_back() -> void:
	var level: Level = await _open()
	var bot := StageBot.new(level, self)
	await bot.dash(Vector3(-3.0, 0.0, -13.0), 12.0)
	await bot.dash(Vector3(-2.5, 0.0, -30.0), 11.0)
	await _grab(bot, level, 1, 7.0)
	await _grab(bot, level, 2, 7.0)
	_check(level.coins_collected == 2 and not (level.get_node("Stage/Gate1") as SectionGate).is_open, "the first coin is missing")
	await bot.go(Vector3(-1.7, 0.0, -40.0))
	await bot.go(Vector3(0.0, 0.0, -30.0))
	await bot.dash(_coin(level, 0).global_position, 8.0)
	_check((level.get_node("Stage/Gate1") as SectionGate).is_open, "the way back up to it works")
	level.ball.reset_to(Transform3D(Basis.IDENTITY, Vector3(-1.0, -11.0, -95.0)))
	await level.ball.teleported
	bot.speed = 4.0
	await bot.go(Vector3(4.0, 0.0, -95.2))
	await bot.go(Vector3(20.5, 0.0, -95.2))
	await bot.go((level.get_node("StarShard") as Node3D).global_position)
	bot.release()
	_check(level.shard_held and bot.falls == 0, "the shard from the landing")
	level.free()


## Falls after the checkpoint, then takes the jump from a standstill.
func _test_checkpoint() -> void:
	var level: Level = await _open()
	var bot := StageBot.new(level, self)
	for index: int in 3:
		_coin(level, index)._on_body_entered(level.ball)
	var checkpoint: Checkpoint = level.get_node("Stage/Checkpoint1")
	level.ball.reset_to(Transform3D(Basis.IDENTITY, checkpoint.global_position + Vector3(0.0, 0.8, 0.6)))
	await level.ball.teleported
	await bot.go(checkpoint.global_position)
	bot.release()
	for _i in 30:
		await physics_frame
		if checkpoint.is_reached:
			break
	_check(checkpoint.is_reached, "checkpoint reached")
	level.ball.reset_to(Transform3D(Basis.IDENTITY, Vector3(-9.0, -14.0, -75.0)))
	for _i in 600:
		await physics_frame
		if bot.falls == 1 and level.state == Level.State.PLAYING:
			break
	_check(level.ball.global_position.distance_to(checkpoint.global_position) < 2.0, "a fall leads back to the checkpoint")
	await bot.dash(Vector3(-2.0, 0.0, -56.0), 15.0)
	await bot.dash(Vector3(-2.0, 0.0, -75.0), 30.0)
	await _finish(level, bot)
	_check(bot.falls == 1, "the jump works from a standstill")
	level.free()


## The camera is a few metres behind the ball and above it.
func _test_hidden() -> void:
	var level: Level = await _open()
	var shard: Vector3 = (level.get_node("StarShard") as Node3D).global_position
	for from: Vector3 in [Vector3(0.0, 3.8, 8.5), Vector3(4.0, 0.0, -13.0), Vector3(-5.0, -3.6, -30.0), Vector3(5.0, -3.6, -44.0),
			Vector3(5.0, -5.0, -58.0), Vector3(-4.0, -7.0, -66.0), Vector3(4.5, -6.0, -75.0), Vector3(-2.0, -8.0, -80.0), Vector3(4.5, -6.5, -84.0),
			Vector3(0.0, -8.0, -94.0), Vector3(-2.0, -8.0, -104.0), Vector3(1.0, -9.0, -110.0)] as Array[Vector3]:
		var sight := PhysicsRayQueryParameters3D.create(from, shard, StagePiece.STAGE_LAYER)
		_check(not level.get_world_3d().direct_space_state.intersect_ray(sight).is_empty(), "no shard to be seen from %s" % from)
	level.free()


## The gatehouses, with their towers and gears, stop him: nobody gets from before one
## to behind it through the air.
func _test_flying() -> void:
	var progress: PlayerProgress = root.get_node(^"GameProgress")
	var chosen: String = progress.selected_character
	progress.selected_character = "pip"
	var level: Level = await _open()
	var bot := StageBot.new(level, self)
	# Where he takes off, where to, and what he must not get past.
	for way: Array in [
			[Vector3(0.0, 0.0, 0.0), Vector3(-2.0, 0.0, -88.0), -54.0], [Vector3(4.0, 0.0, -1.0), Vector3(0.0, 0.0, -66.0), -54.0],
			[Vector3(-4.0, -6.2, -23.0), Vector3(-2.0, 0.0, -88.0), -54.0], [Vector3(6.0, -7.4, -32.0), Vector3(3.0, 0.0, -88.0), -54.0],
			[Vector3(-2.0, -10.3, -75.0), Vector3(-2.0, 0.0, -140.0), -117.0], [Vector3(-5.0, -10.3, -75.0), Vector3(1.0, 0.0, -140.0), -117.0],
			[Vector3(4.5, -9.8, -75.0), Vector3(-2.0, 0.0, -140.0), -117.0], [Vector3(-2.0, -11.7, -94.0), Vector3(-6.0, 0.0, -145.0), -117.0]]:
		for aside: float in [-5.0, 0.0, 5.0]:
			for delay: float in [0.0, 0.3]:
				var landed: Vector3 = await bot.fly(way[0], (way[1] as Vector3) + Vector3(aside, 0.0, 0.0), delay)
				if landed != Vector3.INF and landed.z < way[2]:
					_check(false, "from %s, %.0f aside, he lands at %s" % [way[0], aside, landed])
	_check(_failures == 0, "Pip can't fly past the gatehouses")
	progress.selected_character = chosen
	level.free()


func _coin(level: Level, index: int) -> Collectible:
	var section: Node = level.get_node("Coins/Section1" if index < 3 else "Coins/Section2")
	return section.get_child(index if index < 3 else index - 3) as Collectible


## Takes a coin in passing. If that misses, goes back for it like a player would.
func _grab(bot: StageBot, level: Level, index: int, at_speed: float) -> void:
	var coin: Collectible = _coin(level, index)
	await bot.dash(coin.global_position, at_speed)
	if not coin.is_collected:
		await bot.go(coin.global_position)


func _close_message(level: Level) -> void:
	if level.checkpoint_dialogue.visible and paused:
		_speed_after_message = level.ball.linear_velocity.length()
		level.checkpoint_dialogue.close()


func _track_speed(ball: Ball) -> void:
	_top_speed = maxf(_top_speed, ball.linear_velocity.length())


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
