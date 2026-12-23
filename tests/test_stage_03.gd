extends SceneTree
## Headless check for stage 3: shard intro, bumpers, seesaw and speed. A bot
## clears it twice without falling: flat out, and carrying the shard.
## Run: godot --headless --path . --script res://tests/test_stage_03.gd

const StageBot := preload("res://tests/stage_bot.gd")
const STAGE_PATH := "res://scenes/levels/stage_03.tscn"

var _failures: int = 0
var _top_speed: float = 0.0


func _initialize() -> void:
	await StageBot.choose_character(self)
	await _run(false)
	await _run(true)
	(root.get_node(^"GameProgress") as PlayerProgress).clear()
	for _i in 10:
		await process_frame  # let sounds finish releasing before quitting
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _run(with_shard: bool) -> void:
	print("  -- %s" % ("with the shard" if with_shard else "flat out"))
	var level: Level = load(STAGE_PATH).instantiate()
	_check(ResourceLoader.exists(level.next_level_path), "leads on to the next stage")
	level.next_level_path = ""  # stay in this stage
	level.start_sequence = null  # no opening shot (see test_start_sequence.gd)
	level.results_screen = null  # carry on by itself after a clear
	root.add_child(level)
	for _i in 10:
		await physics_frame
	_check(level.state == Level.State.INTRO and level.intro_dialogue.pages[0].contains("Star Shard"),
		"intro introduces the shard")
	level.intro_dialogue.close()
	await physics_frame
	_check(level.has_shard() and level.get_coins_total() == 7, "7 coins and a shard")
	physics_frame.connect(_track_speed.bind(level.ball))

	var bot := StageBot.new(level, self)
	var coins: Array[Vector3] = []
	for coin: Node in level.get_node("Coins").get_children():
		coins.append((coin as Node3D).global_position)
	await _grab(bot, level, 0, 20.0)
	await bot.dash(Vector3(-0.5, 0.0, -30.0), 11.0)
	await bot.dash(Vector3(-0.4, 0.0, -37.0), 8.0)
	await _grab(bot, level, 1, 7.0)
	await _grab(bot, level, 2, 7.0)
	if with_shard:
		await bot.dash(Vector3(4.5, 0.0, -56.0), 9.0)
		await bot.dash(Vector3(4.5, 0.0, -75.0), 30.0)
		var shard: Vector3 = (level.get_node("StarShard") as Node3D).global_position
		await bot.dash(shard, 6.0)
		await bot.go(shard)
		_check(level.shard_held, "steep ramp reaches the shard")
		await bot.go(Vector3(-1.0, 0.0, -87.0))
	else:
		await bot.dash(Vector3(-2.0, 0.0, -56.0), 15.0)
		await bot.dash(Vector3(-2.0, 0.0, -75.0), 30.0)
	if with_shard:
		await bot.go(coins[3])  # too close after the island to take at speed
	await _grab(bot, level, 3, 10.0)
	await _grab(bot, level, 4, 8.0)
	await bot.dash(Vector3(-1.5, 0.0, -108.0), 8.0)
	await _grab(bot, level, 5, 12.0)
	await _grab(bot, level, 6, 12.0)
	await bot.dash(Vector3(-2.0, 0.0, -134.0), 20.0)
	await bot.go(Vector3(-2.0, 0.0, -145.0))
	bot.release()
	physics_frame.disconnect(_track_speed.bind(level.ball))
	_check(bot.falls == 0, "bot never falls out")
	_check(level.coins_collected == 7 and bot.completed == 1,
		"bot collects all coins and clears the stage (%d coins)" % level.coins_collected)
	if with_shard:
		_check(level.is_shard_obtained(), "shard secured")
	print("       cleared with %.1f s of %.0f s left, top speed %.0f m/s"
		% [level.level_timer.time_remaining, level.level_timer.time_limit, _top_speed])
	level.free()
	await process_frame


## Takes a coin in passing. If that misses, goes back for it like a player would.
func _grab(bot: StageBot, level: Level, index: int, at_speed: float) -> void:
	var coin := level.get_node("Coins").get_child(index) as Collectible
	await bot.dash(coin.global_position, at_speed)
	if not coin.is_collected:
		await bot.go(coin.global_position)


func _track_speed(ball: Ball) -> void:
	_top_speed = maxf(_top_speed, ball.linear_velocity.length())


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
