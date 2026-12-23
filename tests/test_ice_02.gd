extends SceneTree
## Headless check for World 2's second stage: snow lies on the ice before
## corners and in the way uphill, and the stage can be cleared by playing it, with its shard. A simple
## bot steers with the real tilt inputs through every coin and into the goal.
## Run: godot --headless --path . --script res://tests/test_ice_02.gd

const StageBot := preload("res://tests/stage_bot.gd")
const STAGE_PATH := "res://scenes/levels/ice_02.tscn"
const TOP: float = 3.7424
const LAST_STOP := Vector3(9.54, TOP, -57.57)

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
	_check("snow" in intro.pages[0], "the intro explains snow")
	_level.intro_dialogue = null
	root.add_child(_level)
	await _wait_until(func() -> bool: return _level.state == Level.State.PLAYING, 200)

	_check(_level.get_coins_total() == 10 and _level.has_shard(), "10 coins and a shard")
	var patches: Array[Node] = _level.find_children("Snow*", "Area3D", true, false)
	_check(patches.size() == 10 and patches.all(_lies_on_ice), "10 patches of snow, flat on the ice")

	var bot := StageBot.new(_level, self)
	bot.speed = 4.0
	var coins: Array[Vector3] = []
	for coin: Node in _level.get_node("Coins").get_children():
		coins.append((coin as Node3D).global_position)
	var goal: Vector3 = (_level.get_node("Goal") as Node3D).global_position
	var route: Array[Vector3] = [coins[0], Vector3(0.0, 0.0, -13.5), Vector3(0.0, 0.0, -19.5), coins[1],
		Vector3(3.0, 0.0, -20.0), coins[2], coins[3], Vector3(18.0, 0.0, -20.0), coins[4], Vector3(23.5, 0.0, -20.0),
		coins[5], Vector3(23.5, TOP * 0.45, -31.8), coins[6], Vector3(24.8, TOP, -39.0), Vector3(23.5, TOP, -43.5),
		Vector3(23.5, TOP, -49.0), coins[7], Vector3(16.0, TOP, -56.8), LAST_STOP, coins[8],
		Vector3(-1.5, TOP, -57.57), coins[9], Vector3(-6.8, TOP, -57.57), Vector3(-11.0, TOP, -57.57),
		goal + Vector3(-1.0, 0.0, 0.0)]
	for point: Vector3 in route:
		await bot.go(point)
		if point == LAST_STOP:
			await _fetch_shard(bot)
	bot.release()
	_check(bot.falls == 0, "bot never falls out")
	_check(_level.coins_collected == 10 and bot.completed == 1, "bot collects all coins and clears the stage (%d coins)" % _level.coins_collected)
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


## Out along the narrow ice, around the snowy corner and back.
func _fetch_shard(bot: StageBot) -> void:
	var corner: Vector3 = (_level.get_node("Stage/SnowShard") as Node3D).global_position
	await bot.go(corner)
	await bot.go((_level.get_node("StarShard") as Node3D).global_position)
	_check(_level.shard_held, "snowy corner leads to the shard")
	await bot.go(corner)
	await bot.go(LAST_STOP)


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
