extends SceneTree
## Headless check for stage 4: fast, precise, a climb, then fast again, with a
## gate and a checkpoint between the parts. A bot
## clears it twice without falling: flat out, and carrying the shard.
## Run: godot --headless --path . --script res://tests/test_stage_04.gd

const StageBot := preload("res://tests/stage_bot.gd")
const STAGE_PATH := "res://scenes/levels/stage_04.tscn"

var _failures: int = 0
var _top_speed: float = 0.0
var _dialogue_seen: bool = false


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
	level.next_level_path = ""  # stay in this stage
	level.start_sequence = null  # no opening shot (see test_start_sequence.gd)
	level.results_screen = null  # carry on by itself after a clear
	root.add_child(level)
	for _i in 10:
		await physics_frame
	_check(level.has_shard() and level.get_coins_total() == 10, "10 coins and a shard")
	physics_frame.connect(_track_speed.bind(level.ball))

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
	var x_2: float = lift_2.global_position.x
	var lift_1_low := Vector3(x_1, -9.454, lift_1.global_position.z)
	var lift_2_low := Vector3(x_2, -4.454, lift_2.global_position.z)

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
	bot.speed = 3.5
	if with_shard:
		level.checkpoint_dialogue.pages.clear()  # its pause is checked in the other run
		level._checkpoint_dialogue_shown = true
		await bot.go(Vector3(8.0, 0.0, -59.4))
	else:
		physics_frame.connect(_close_dialogue.bind(level))
		await bot.go(Vector3(8.0, 0.0, -59.4))
		physics_frame.disconnect(_close_dialogue.bind(level))
		_check(_dialogue_seen, "first checkpoint shows its message")
	# Precise: thin bridge, rocking platform, slider.
	await bot.go(coins[2])
	await bot.go(Vector3(17.5, 0.0, -59.4))
	await bot.go(coins[3])
	await bot.go(Vector3(24.8, 0.0, -59.4))
	await bot.wait_for(slider, Vector3(28.2, -9.454, -61.4), Vector3(24.8, 0.0, -59.4))
	await bot.wait_at(Vector3(24.8, 0.0, -59.4), func() -> bool: return slider.global_position.z > -60.6)
	bot.speed = 5.0
	await bot.go(Vector3(28.0, 0.0, -59.0))
	await bot.ride(slider, func() -> bool: return level.coins_collected == 5, Vector3(0.0, 0.0, 1.0))
	await bot.go(Vector3(32.5, 0.0, -57.5))
	_check(gate_2.is_open, "second gate opens")
	# Climb.
	await bot.go(Vector3(x_1, 0.0, -59.4))
	await bot.wait_for(lift_1, lift_1_low, Vector3(x_1, 0.0, -61.9))
	await bot.ride(lift_1, func() -> bool: return lift_1.global_position.y > -4.5)
	await bot.go(Vector3(x_2 - 0.4, 0.0, -65.5))
	await bot.wait_for(lift_2, lift_2_low, Vector3(x_2, 0.0, -64.0))
	await bot.ride(lift_2, func() -> bool: return lift_2.global_position.y > 0.5)
	await bot.go(Vector3(x_2, 0.0, -48.5))
	_check(gate_3.is_open and level.coins_collected == 7, "third gate opens at the top (%d coins)" % level.coins_collected)
	if with_shard:
		await _fetch_shard(level, bot)
		await bot.go(Vector3(x_2, 0.0, -46.0))
	else:
		# Roll off the far side on purpose: back at the last checkpoint, coins kept.
		var checkpoint: Node3D = stage.get_node("Checkpoint3")
		level.ball.reset_to(Transform3D(Basis.IDENTITY, Vector3(x_2 - 12.0, 0.0, -46.0)))
		await level.ball_respawned
		_check(level.ball.global_position.distance_to(checkpoint.global_position) < 1.5
			and level.coins_collected == 7 and level.health == 75, "a fall respawns at the top, coins kept")
		bot.falls = 0
	# Fast: the long drop, the second jump and the tightrope.
	await bot.dash(Vector3(x_2, 0.0, -41.5), 8.0)
	await bot.dash(Vector3(x_2 + 2.0, 0.0, -26.0), 14.0)
	await bot.dash(Vector3(x_2 - 0.4, 0.0, -12.0), 25.0)
	await bot.dash(Vector3(x_2, 0.0, 2.0), 25.0)
	await bot.go(coins[8])
	await bot.go(coins[7])
	bot.speed = 4.0
	await bot.go(Vector3(x_2, 0.0, 26.0))
	await bot.dash(coins[9], 10.0)
	await bot.dash(Vector3(x_2, 0.0, 49.0), 14.0)
	await bot.go((level.get_node("Goal") as Node3D).global_position + Vector3(0.0, 0.0, 1.0))
	bot.release()
	physics_frame.disconnect(_track_speed.bind(level.ball))
	_check(bot.falls == 0, "bot never falls out by itself")
	_check(level.coins_collected == 10 and bot.completed == 1,
		"bot collects all coins and clears the stage (%d coins)" % level.coins_collected)
	if with_shard:
		_check(level.is_shard_obtained(), "shard secured")
	print("       cleared with %.1f s of %.0f s left, top speed %.0f m/s"
		% [level.level_timer.time_remaining, level.level_timer.time_limit, _top_speed])
	level.free()
	await process_frame


## Out along the thin walkway and back.
func _fetch_shard(level: Level, bot: StageBot) -> void:
	bot.speed = 2.5
	var walkway: NarrowBridge = level.get_node("Stage/ShardBridge")
	var path: Array[Vector3] = [walkway.global_position + Vector3(-2.0, 0.0, 0.0)]
	for i in range(1, 9):
		path.append(walkway.to_global(walkway._centre_line_transform(walkway.length * i / 8.0).origin))
	path.append((level.get_node("StarShard") as Node3D).global_position)
	for point: Vector3 in path:
		await bot.go(point)
	_check(level.shard_held, "thin walkway reaches the shard")
	path.reverse()
	for point: Vector3 in path:
		await bot.go(point)
	bot.speed = 5.0


func _close_dialogue(level: Level) -> void:
	if level.checkpoint_dialogue.visible and paused:
		_dialogue_seen = true
		level.checkpoint_dialogue.close()


func _track_speed(ball: Ball) -> void:
	_top_speed = maxf(_top_speed, ball.linear_velocity.length())


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
