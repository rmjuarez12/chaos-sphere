extends SceneTree
## Headless check for stage 2: moving platforms, no shard, and a bot that
## rides every platform, collects all coins and clears it without falling.
## Run: godot --headless --path . --script res://tests/test_stage_02.gd

const StageBot := preload("res://tests/stage_bot.gd")
const STAGE_PATH := "res://scenes/levels/stage_02.tscn"

var _failures: int = 0


func _initialize() -> void:
	await StageBot.choose_character(self)
	var level: Level = load(STAGE_PATH).instantiate()
	_check(ResourceLoader.exists(level.next_level_path), "leads on to the next stage")
	level.next_level_path = ""  # stay in this stage
	level.start_sequence = null  # no opening shot (see test_start_sequence.gd)
	level.results_screen = null  # carry on by itself after a clear
	root.add_child(level)
	var bot := StageBot.new(level, self)
	var ferry: Node3D = level.get_node("Stage/Ferry")
	var slider: Node3D = level.get_node("Stage/SideSlider")
	var elevator: Node3D = level.get_node("Stage/Elevator")
	for _i in 10:
		await physics_frame
	_check(level.state == Level.State.PLAYING, "starts right away (no dialogue)")
	_check(level.get_coins_total() == 7 and not level.has_shard(), "7 coins and no shard")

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

	for _i in 10:
		await process_frame  # let sounds finish releasing before quitting
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
