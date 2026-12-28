extends SceneTree
## Headless check for World 2's second stage: snow lies on the ice before
## corners and in the way uphill, and the stage can be cleared by playing it, with
## or without its shard. A simple bot steers with the real tilt inputs through every
## coin and into the goal. The shard can't be seen from the way, and Pip can't fly
## to the goal from the floors before the climb.
## Run: godot --headless --path . --script res://tests/test_ice_02.gd
## Add "-- shard" (or main, hidden, fly) to run only that part.

const StageBot := preload("res://tests/stage_bot.gd")
const STAGE_PATH := "res://scenes/levels/ice_02.tscn"
const TOP: float = 3.4346
## Where the run-up for the climb starts.
const FOOT := Vector3(23.4, 0.0, -17.4)
const LAST_STOP := Vector3(9.54, TOP, -58.57)

var _failures: int = 0
var _level: Level
var _respawns: int = 0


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


func _open() -> void:
	_respawns = 0
	_level = load(STAGE_PATH).instantiate()
	_check(ResourceLoader.exists(_level.next_level_path), "leads on")
	_level.next_level_path = ""  # restart instead, so the test stays here
	_level.ball_respawned.connect(func() -> void: _respawns += 1)
	_level.goal_sequence.orbit_duration = 0.3
	_level.goal_sequence.float_duration = 0.2
	_level.start_sequence = null
	_level.results_screen = null
	var intro: DialogueBox = _level.intro_dialogue
	_check("snow" in intro.pages[0], "the intro explains snow")
	_level.intro_dialogue = null
	root.add_child(_level)
	await _wait_until(func() -> bool: return _level.state == Level.State.PLAYING, 200)


func _play(with_shard: bool) -> void:
	await _open()
	_check(_level.get_coins_total() == 10 and _level.has_shard(), "10 coins and a shard")
	var patches: Array[Node] = _level.find_children("Snow*", "Area3D", true, false)
	_check(_gate_guards_checkpoint(), "a gate before the checkpoint")
	_check(patches.size() == 10 and patches.all(_lies_on_ice), "10 patches of snow, flat on the ice")

	var bot := StageBot.new(_level, self)
	bot.speed = 4.0
	var coins: Array[Vector3] = []
	for coin: Node in _level.find_children("Coin?*", "Area3D", true, false):
		coins.append((coin as Node3D).global_position)
	var goal: Vector3 = (_level.get_node("Goal") as Node3D).global_position
	var route: Array[Vector3] = [coins[0], Vector3(0.0, 0.0, -13.5), Vector3(0.0, 0.0, -19.5), coins[1],
		Vector3(3.0, 0.0, -20.0), coins[2], coins[3], Vector3(18.0, 0.0, -20.0), coins[4], FOOT, Vector3(23.5, TOP, -44.5),
		Vector3(23.5, TOP, -50.0), coins[7], Vector3(16.0, TOP, -57.8), LAST_STOP, coins[8],
		Vector3(-1.5, TOP, -58.57), coins[9], Vector3(-6.8, TOP, -58.57), Vector3(-11.0, TOP, -58.57),
		goal + Vector3(-1.0, 0.0, 0.0)]
	for point: Vector3 in route:
		await bot.go(point)
		if point == FOOT:
			await bot.attempt(_climb.bind(bot, coins[5], coins[6]), func() -> bool: return _level.ball.global_position.y > TOP and (_level.get_node("Stage/Gate") as SectionGate).is_open)
			print("       tries for the climb: %d" % bot.tries)
		if with_shard and point == LAST_STOP:
			await _fetch_shard(bot)
	bot.release()
	_check(bot.falls == 0, "bot never falls out")
	_check(_level.coins_collected == 10 and bot.completed == 1, "bot collects all coins and clears the stage (%d coins)" % _level.coins_collected)
	_check(_level.is_shard_obtained() == with_shard, "shard secured" if with_shard else "without the shard")
	var timer: LevelTimer = _level.level_timer
	print("       cleared with %.1f s of %.0f s left, %d damage" % [timer.time_remaining, timer.time_limit, _level.damage_taken])
	_check(timer.time_remaining > timer.time_limit * 0.4, "with time to spare")

	await _wait_until(func() -> bool: return _respawns >= 2, 300)
	_check(_level.state == Level.State.PLAYING, "starts over")
	_level.free()


## With a run-up, and without slowing down on the way.
func _climb(bot: StageBot, first_coin: Vector3, second_coin: Vector3) -> void:
	await bot.settle(FOOT)
	for point: Vector3 in [first_coin, second_coin, Vector3(23.4, TOP, -40.5)]:
		await bot.dash(point, 10.0)
	await bot.go(Vector3(23.4, TOP, -42.0))


## Out along the narrow ice, around the snowy corner behind the hall, and back.
func _fetch_shard(bot: StageBot) -> void:
	var before: float = _level.level_timer.time_remaining
	var corner: Vector3 = (_level.get_node("Stage/SnowShard") as Node3D).global_position
	await bot.go(corner)
	await bot.go((_level.get_node("StarShard") as Node3D).global_position)
	_check(_level.shard_held, "snowy corner leads to the shard behind the hall")
	await bot.go(corner)
	await bot.go(LAST_STOP)
	print("       %.1f s there and back" % (before - _level.level_timer.time_remaining))


## The camera is a few metres behind the ball and above it.
func _test_hidden() -> void:
	await _open()
	var shard: Vector3 = (_level.get_node("StarShard") as Node3D).global_position
	for from: Vector3 in [Vector3(0.0, 3.8, 8.5), Vector3(-3.0, 3.8, 4.0), Vector3(3.0, 3.8, 4.0), Vector3(0.0, 3.8, -8.0), Vector3(-2.0, 3.8, -16.0),
			Vector3(3.0, 3.8, -20.0), Vector3(12.0, 3.8, -20.0), Vector3(20.0, 3.8, -18.0), Vector3(23.5, 5.0, -26.0), Vector3(23.5, 7.2, -40.0),
			Vector3(23.4, 7.2, -46.0), Vector3(21.0, 7.2, -54.0), Vector3(15.0, 7.2, -58.6), Vector3(2.0, 7.2, -58.6), Vector3(-5.0, 7.2, -58.6)] as Array[Vector3]:
		var sight := PhysicsRayQueryParameters3D.create(from, shard, StagePiece.STAGE_LAYER)
		_check(not _level.get_world_3d().direct_space_state.intersect_ray(sight).is_empty(), "no shard to be seen from %s" % from)
	_level.free()


## Not even in Time Attack, where no gate is in the way.
func _test_flying() -> void:
	var progress: PlayerProgress = root.get_node(^"GameProgress")
	var chosen: String = progress.selected_character
	progress.selected_character = "pip"
	await _open()
	var bot := StageBot.new(_level, self)
	var furthest: float = INF
	for from: Vector3 in [Vector3(-3.0, 0.0, 3.0), Vector3(3.0, 0.0, 3.0), Vector3(-2.0, 0.0, -17.0), Vector3(2.0, 0.0, -21.5), Vector3(12.0, 0.0, -21.5), Vector3(22.0, 0.0, -21.0)] as Array[Vector3]:
		for to: Vector3 in [Vector3(-14.0, 0.0, -58.6), Vector3(-9.5, 0.0, -56.0), Vector3(-4.0, 0.0, -58.6), Vector3(5.0, 0.0, -58.6), Vector3(9.5, 0.0, -58.6)] as Array[Vector3]:
			for delay: float in [0.0, 0.3]:
				var landed: Vector3 = await bot.fly(from, to, delay)
				if landed != Vector3.INF and landed.y > TOP - 0.5 and landed.z < -53.0:
					print("       from %s to %s he lands at %s" % [from, to, landed])
					furthest = minf(furthest, landed.x)
	_check(furthest == INF, "Pip can't fly past the climb to the last floors (x = %.0f at best)" % furthest)
	progress.selected_character = chosen
	_level.free()


## Seven coins open it, and it stands right before the checkpoint.
func _gate_guards_checkpoint() -> bool:
	var gate: SectionGate = _level.get_node("Stage/Gate")
	var checkpoint: Checkpoint = _level.get_node("Stage/Checkpoint")
	return not gate.is_open and checkpoint.is_locked and gate.section.get_child_count() == 7 and gate.width == checkpoint.width


## The ball feels the patch only where it touches the floor below.
func _lies_on_ice(patch: SurfacePatch) -> bool:
	var up: Vector3 = patch.global_basis.y
	var query := PhysicsRayQueryParameters3D.create(patch.global_position + up, patch.global_position - up, StagePiece.STAGE_LAYER)
	var hit: Dictionary = _level.get_world_3d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and (hit["position"] as Vector3).distance_to(patch.global_position) < 0.02 \
			and (hit["normal"] as Vector3).dot(up) > 0.9999 and (hit["collider"] as StagePiece).floor_surface != null


func _wait_until(condition: Callable, max_frames: int) -> void:
	for _i in max_frames:
		if condition.call():
			return
		await physics_frame


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
