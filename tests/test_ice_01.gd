extends SceneTree
## Headless check for World 2's first stage: it's built on slick ice, and can be
## cleared by playing it, with its shard. A simple bot steers with the real tilt
## inputs through every coin and into the goal.
## Run: godot --headless --path . --script res://tests/test_ice_01.gd

const StageBot := preload("res://tests/stage_bot.gd")
const STAGE_PATH := "res://scenes/levels/ice_01.tscn"
const LOW: float = -1.4624
const SHARD_AFTER_COIN: int = 4

var _failures: int = 0
var _level: Level
var _respawns: int = 0


func _initialize() -> void:
	await StageBot.choose_character(self)
	_level = load(STAGE_PATH).instantiate()
	_check(ResourceLoader.exists(_level.next_level_path), "leads on")
	_level.next_level_path = ""  # restart instead, so the test stays here
	_level.ball_respawned.connect(func() -> void: _respawns += 1)
	_level.goal_sequence.orbit_duration = 0.3
	_level.goal_sequence.float_duration = 0.2
	_level.start_sequence = null
	_level.results_screen = null
	var intro: DialogueBox = _level.intro_dialogue
	_check("slick ice" in intro.pages[0], "the intro explains slick ice")
	_level.intro_dialogue = null
	root.add_child(_level)
	await _wait_until(func() -> bool: return _level.state == Level.State.PLAYING, 200)

	_check(_level.get_coins_total() == 8 and _level.has_shard(), "8 coins and a shard")
	var ice: Array[Node] = _level.find_children("*", "StaticBody3D", true, false).filter(func(n: Node) -> bool:
		return n is StagePiece and (n as StagePiece).floor_surface != null)
	_check(ice.size() == 6, "6 floors of ice (%d)" % ice.size())
	var pads: Array = ["StartPad", "RestPad", "ShardStep", "ShardPad", "TopPad", "MidPad", "GoalPad"].map(func(n: String) -> Node: return _level.get_node("Stage/" + n))
	_check(pads.all(func(n: Node) -> bool: return (n as StagePiece).floor_surface == null), "with stone to stop on in between")

	var bot := StageBot.new(_level, self)
	var coins: Array[Vector3] = []
	for coin: Node in _level.get_node("Coins").get_children():
		coins.append((coin as Node3D).global_position)
	var goal: Vector3 = (_level.get_node("Goal") as Node3D).global_position
	var shard: Vector3 = (_level.get_node("StarShard") as Node3D).global_position
	var route: Array[Vector3] = [coins[0], coins[1], Vector3(0.0, 0.0, -24.5), Vector3(0.0, 0.0, -30.0), coins[2],
		Vector3(0.0, 0.0, -31.0), coins[3], coins[4], Vector3(4.0, 0.0, -41.0), Vector3(11.0, 0.0, -41.0),
		Vector3(24.0, LOW, -41.0), coins[5], coins[6], Vector3(43.0, LOW, -41.0), Vector3(49.0, LOW, -41.0), coins[7],
		Vector3(61.0, LOW, -41.0), goal + Vector3(1.0, 0.0, 0.0)]
	for point: Vector3 in route:
		await bot.go(point)
		if point == coins[SHARD_AFTER_COIN - 1]:
			await _fetch_shard(bot, shard)
	bot.release()
	_check(bot.falls == 0, "bot never falls out")
	_check(_level.coins_collected == 8 and bot.completed == 1, "bot collects all coins and clears the stage (%d coins)" % _level.coins_collected)
	_check(_level.is_shard_obtained(), "shard secured")
	var timer: LevelTimer = _level.level_timer
	print("       cleared with %.1f s of %.0f s left, %d damage" % [timer.time_remaining, timer.time_limit, _level.damage_taken])
	_check(timer.time_remaining > timer.time_limit * 0.4, "with time to spare")

	await _wait_until(func() -> bool: return _respawns >= 2, 300)
	_check(_level.state == Level.State.PLAYING, "starts over")
	for _i in 10:
		await process_frame  # let sounds finish releasing before quitting
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


## Over the stone step, along the narrow ice and back.
func _fetch_shard(bot: StageBot, shard: Vector3) -> void:
	var way_back: Array[Vector3] = [Vector3(-19.7, 0.0, -41.0), Vector3(-10.5, 0.0, -41.0), Vector3(-6.0, 0.0, -41.0)]
	for point: Vector3 in [Vector3(-6.0, 0.0, -41.0), Vector3(-10.5, 0.0, -41.0), shard]:
		await bot.go(point)
	_check(_level.shard_held, "narrow ice reaches the shard")
	for point: Vector3 in way_back:
		await bot.go(point)


func _wait_until(condition: Callable, max_frames: int) -> void:
	for _i in max_frames:
		if condition.call():
			return
		await physics_frame


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
