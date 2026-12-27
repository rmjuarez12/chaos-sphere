extends SceneTree
## Headless check for stage 2: a bot rides every platform, collects all coins and
## clears it without falling, also with the shard. That one can't be seen from the
## way, and Pip can't fly straight to the goal.
## Run: godot --headless --path . --script res://tests/test_stage_02.gd

const StageBot := preload("res://tests/stage_bot.gd")
const STAGE_PATH := "res://scenes/levels/stage_02.tscn"

var _failures: int = 0


func _initialize() -> void:
	await StageBot.choose_character(self)
	await process_frame
	var only: PackedStringArray = OS.get_cmdline_user_args()
	var tests: Dictionary[String, Callable] = {
		"main": _play.bind(false), "shard": _play.bind(true), "hidden": _test_hidden, "fly": _test_flying,
	}
	var chosen: Array = tests.keys().filter(func(n: String) -> bool: return only.has(n))
	for test: String in tests.keys() if chosen.is_empty() else chosen:
		print("  -- %s" % test)
		await tests[test].call()
	for _i in 10:
		await process_frame  # let sounds finish releasing before quitting
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _open() -> Level:
	var level: Level = load(STAGE_PATH).instantiate()
	_check(ResourceLoader.exists(level.next_level_path), "leads on to the next stage")
	level.next_level_path = ""  # stay in this stage
	level.start_sequence = null  # no opening shot (see test_start_sequence.gd)
	level.results_screen = null  # carry on by itself after a clear
	_check(level.intro_dialogue.pages[0].contains("Star Shard"), "the intro introduces the shard")
	level.intro_dialogue = null
	root.add_child(level)
	for _i in 10:
		await physics_frame
	return level


func _play(with_shard: bool) -> void:
	var level: Level = await _open()
	var bot := StageBot.new(level, self)
	var ferry: Node3D = level.get_node("Stage/Ferry")
	var slider: Node3D = level.get_node("Stage/SideSlider")
	var elevator: Node3D = level.get_node("Stage/Elevator")
	_check(level.get_coins_total() == 7 and level.has_shard(), "7 coins and a shard")

	var coins: Array[Vector3] = []
	for coin: Node in level.get_node("Coins").get_children():
		coins.append((coin as Node3D).global_position)
	var z: float = elevator.global_position.z

	await bot.go(coins[0])
	await bot.wait_for(ferry, Vector3(0.0, -0.25, -7.1), Vector3(0.0, 0.0, -3.8))
	await bot.ride(ferry, func() -> bool: return ferry.global_position.z < -12.85)
	_check(level.coins_collected == 2, "ferry carries the bot across the gap (%d coins)" % level.coins_collected)
	await bot.go(Vector3(0.0, 0.0, -17.0))
	await bot.go(coins[2])
	if with_shard:
		await _get_shard(level, bot)
	await bot.wait_for(slider, Vector3(2.0, -0.25, -23.1), Vector3(2.5, 0.0, -19.6))
	await bot.go(coins[3])
	await bot.ride(slider, func() -> bool: return slider.global_position.x < 1.5)
	await bot.go(Vector3(0.5, 0.0, -27.0))
	await bot.go(coins[4])
	_check(level.coins_collected == 5, "slider and turntable crossed (%d coins)" % level.coins_collected)
	await bot.go(Vector3(2.0, 0.0, z))
	await bot.wait_for(elevator, Vector3(12.2, -0.25, z), Vector3(8.4, 0.0, z))
	await bot.ride(elevator, func() -> bool: return elevator.global_position.y > 2.72)
	await bot.go(Vector3(16.0, 0.0, z))
	await bot.go(coins[6])
	await bot.go(Vector3(16.0, 0.0, z))
	await bot.go(Vector3(20.0, 0.0, z))
	bot.release()
	_check(bot.falls == 0, "bot never falls out")
	_check(level.coins_collected == 7 and bot.completed == 1,
		"bot collects all coins and clears the stage (%d coins)" % level.coins_collected)
	print("       cleared with %.1f s of %.0f s left"
		% [level.level_timer.time_remaining, level.level_timer.time_limit])
	level.free()


## Through the gap in the rail, over the second turntable, behind the windmill and back.
func _get_shard(level: Level, bot: StageBot) -> void:
	var shard: StarShard = level.get_node("StarShard")
	var before: float = level.level_timer.time_remaining
	bot.speed = 3.5
	for point: Vector3 in [Vector3(-3.0, 0.0, -19.6), Vector3(-12.8, 0.0, -19.6), Vector3(-17.0, 0.0, -18.5), Vector3(-18.0, 0.0, -16.5),
			Vector3(-18.0, 0.0, -14.0), Vector3(-18.0, 0.0, -10.9)] as Array[Vector3]:
		await bot.go(point)
	_check(shard.is_collected, "the shard behind the windmill")
	for point: Vector3 in [Vector3(-18.0, 0.0, -14.0), Vector3(-18.0, 0.0, -16.5), Vector3(-16.0, 0.0, -19.6), Vector3(-12.8, 0.0, -19.6),
			Vector3(-3.0, 0.0, -19.6), Vector3(0.0, 0.0, -18.0)] as Array[Vector3]:
		await bot.go(point)
	bot.speed = 5.0
	print("       %.1f s there and back" % (before - level.level_timer.time_remaining))


## The camera is a few metres behind the ball and above it.
func _test_hidden() -> void:
	var level: Level = await _open()
	var shard: Vector3 = (level.get_node("StarShard") as Node3D).global_position
	for from: Vector3 in [Vector3(0.0, 3.8, 8.5), Vector3(-3.0, 3.8, 4.0), Vector3(0.0, 3.8, -4.0), Vector3(0.0, 3.8, -11.0),
			Vector3(-2.0, 3.8, -16.0), Vector3(0.0, 3.8, -22.0)] as Array[Vector3]:
		var sight := PhysicsRayQueryParameters3D.create(from, shard, StagePiece.STAGE_LAYER)
		_check(not level.get_world_3d().direct_space_state.intersect_ray(sight).is_empty(), "no shard to be seen from %s" % from)
	level.free()


## The mill's great wheel is in the way of flying straight to the goal.
func _test_flying() -> void:
	var progress: PlayerProgress = root.get_node(^"GameProgress")
	var chosen: String = progress.selected_character
	progress.selected_character = "pip"
	var level: Level = await _open()
	var bot := StageBot.new(level, self)
	var goal: Vector3 = (level.get_node("Goal") as Node3D).global_position
	var nearest: float = INF
	for from: Vector3 in [Vector3(-3.5, 0.0, 3.5), Vector3(3.5, 0.0, 3.5), Vector3(3.5, 0.0, -3.5), Vector3(0.0, 0.0, -18.0)] as Array[Vector3]:
		for aside: float in [-8.0, -4.0, 0.0, 4.0]:
			for delay: float in [0.0, 0.3]:
				var landed: Vector3 = await bot.fly(from, goal + Vector3(aside, 0.0, -aside) * 0.5, delay)
				if landed != Vector3.INF:
					var distance: float = Vector2(landed.x - goal.x, landed.z - goal.z).length()
					if distance < 10.0:
						print("       from %s, %.0f aside, he lands at %s" % [from, aside, landed])
					nearest = minf(nearest, distance)
	_check(nearest > 10.0, "Pip can't fly from the first two floors to the goal (%.0f m from it at best)" % nearest)
	progress.selected_character = chosen
	level.free()


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
