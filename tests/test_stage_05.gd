extends SceneTree
## Headless check for stage 5, the finale: spiral and sweeper arena, crumbling
## path, launchers, then bobsled bends and the big leap. A bot clears it twice:
## flat out, and carrying the shard from behind the tower. That one can't be seen
## from the way, and Pip can't fly past the gatehouse on the path or the Great Clock.
## Run: godot --headless --path . --script res://tests/test_stage_05.gd

const StageBot := preload("res://tests/stage_bot.gd")
const STAGE_PATH := "res://scenes/levels/stage_05.tscn"

var _failures: int = 0
var _top_speed: float = 0.0
var _crumbled: int = 0


func _initialize() -> void:
	await StageBot.choose_character(self)
	await process_frame
	var only: PackedStringArray = OS.get_cmdline_user_args()
	var tests: Dictionary[String, Callable] = {
		"flat": _run.bind(false), "shard": _run.bind(true), "hidden": _test_hidden, "fly": _test_flying,
	}
	var chosen: Array = tests.keys().filter(func(n: String) -> bool: return only.has(n))
	for test: String in tests.keys() if chosen.is_empty() else chosen:
		await tests[test].call()
	(root.get_node(^"GameProgress") as PlayerProgress).clear()
	for _i in 10:
		await process_frame  # let sounds finish releasing before quitting
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _open() -> Level:
	var level: Level = load(STAGE_PATH).instantiate()
	level.intro_dialogue.queue_free()
	level.intro_dialogue = null
	(level.goal_sequence as RiftGoalSequence).tear_duration = 0.2
	(level.goal_sequence as RiftGoalSequence).fly_duration = 0.2
	(level.goal_sequence as RiftGoalSequence).dialogue = null
	level.next_level_path = ""  # stay in this stage
	level.start_sequence = null  # no opening shot (see test_start_sequence.gd)
	level.results_screen = null  # carry on by itself after a clear
	root.add_child(level)
	for _i in 10:
		await physics_frame
	return level


func _run(with_shard: bool) -> void:
	print("  -- %s" % ("with the shard" if with_shard else "flat out"))
	_crumbled = 0
	var level: Level = await _open()
	_check(level.has_shard() and level.get_coins_total() == 12, "12 coins and a shard")
	physics_frame.connect(_track_speed.bind(level.ball))
	var stage: Node = level.get_node("Stage")
	for piece: Node in stage.get_children():
		if piece is CrumblingTile:
			(piece as CrumblingTile).crumbled.connect(func() -> void: _crumbled += 1)

	var bot := StageBot.new(level, self)
	var ball: Ball = level.ball
	var coins: Array[Vector3] = []
	for section: Node in level.get_node("Coins").get_children():
		for coin: Node in section.get_children():
			coins.append((coin as Node3D).global_position)

	# Fast: down the chute, around the spiral, jump into the arena.
	await _ride_pipe(bot, stage.get_node("Spiral"), 20.0)
	await _ride_pipe(bot, stage.get_node("SpiralExit"), 24.0)
	var arena: Vector3 = (stage.get_node("ArenaSweeper") as Node3D).global_position
	await bot.dash(arena + Vector3(9.0, 0.0, 1.5), 24.0)
	_report("arena", level)
	# On to the far wall, then round the edge, out of the scythe's reach, with one
	# quick step in for a coin.
	await _skirt(bot, arena, coins[2])
	await _skirt(bot, arena, arena + Vector3(-8.4, 0.0, 8.4))
	await _skirt(bot, arena, coins[0])
	await _skirt(bot, arena, arena + Vector3(-8.7, 0.0, -8.0))
	var sweeper: Node3D = stage.get_node("ArenaSweeper")
	await bot.wait_at(arena + Vector3(-8.7, 0.0, -8.0), _bar_just_passed.bind(sweeper, coins[1]))
	await bot.go(coins[1])
	await _skirt(bot, arena, arena + Vector3(-7.5, 0.0, -8.7))
	await _skirt(bot, arena, arena + Vector3(0.0, 0.0, -8.9))
	_check((stage.get_node("Gate1") as SectionGate).is_open, "first gate opens")
	# Precise: crumbling tiles, turntable, two sliders crossing.
	var path: Vector3 = (stage.get_node("Pad1") as Node3D).global_position
	bot.speed = 4.0
	await bot.wait_at(path + Vector3(0.0, 0.0, -5.0), func() -> bool:
		return bot._distance_to(path + Vector3(0.0, 0.0, -5.0)) < 0.6 and ball.linear_velocity.length() < 0.5)
	_report("crumbling path", level)
	bot.speed = 6.0
	for tile: String in ["Tile1", "Tile2", "TileSide1", "TileSide2", "Tile3"]:
		var at: Vector3 = (stage.get_node(tile) as Node3D).global_position
		await bot.wait_at(at, func() -> bool: return bot._distance_to(at) < 0.9)  # turns early: they drop soon
	for tile: String in ["Tile4", "Tile5", "Tile6", "Tile7"]:  # no time to stop here
		await bot.dash((stage.get_node(tile) as Node3D).global_position, 4.5)
	await bot.go(path + Vector3(0.0, 0.0, -25.5))
	_check(_crumbled > 0, "tiles crumble behind the ball (%d so far)" % _crumbled)
	bot.speed = 5.0
	await bot.go(path + Vector3(-2.5, 0.0, -29.5))
	await bot.go(coins[4])
	await bot.go(path + Vector3(-1.2, 0.0, -34.6))
	var slider_a: Node3D = stage.get_node("SliderA")
	var slider_b: Node3D = stage.get_node("SliderB")
	await bot.wait_at(path + Vector3(-1.2, 0.0, -34.6),
		func() -> bool: return absf(slider_a.global_position.x - path.x + 2.9) < 0.3)
	await bot.ride(slider_a, func() -> bool:
		var aligned: bool = absf(slider_a.global_position.x - slider_b.global_position.x) < 1.0
		return aligned and bot._distance_to(slider_a.global_position) < 1.0)
	await bot.ride(slider_b, func() -> bool: return level.coins_collected == 6, Vector3(-0.6, 0.0, 0.0))
	await bot.ride(slider_b, func() -> bool: return absf(slider_b.global_position.x - path.x) < 1.5)
	await bot.go(path + Vector3(0.0, 0.0, -46.0))
	_check((stage.get_node("Gate2") as SectionGate).is_open, "second gate opens")
	# Climb: launched to the ledge, then onto the moving platform.
	await bot.go(path + Vector3(0.0, 0.0, -52.0))
	_report("launcher", level)
	await bot.go(path + Vector3(0.0, 0.0, -53.7))
	await bot.wait_at(path + Vector3(0.0, 0.0, -61.0), func() -> bool: return ball.global_position.z < path.z - 59.0 and ball.is_on_ground())
	_check(ball.global_position.y > path.y + 5.5, "launcher reaches the ledge")
	await bot.go(path + Vector3(0.0, 0.0, -60.0))
	await bot.go(coins[6])
	await bot.go(path + Vector3(0.0, 0.0, -60.5))
	await bot.go(path + Vector3(4.2, 0.0, -61.0))
	await bot.go(path + Vector3(4.2, 0.0, -65.0))
	await bot.go(coins[7])
	await bot.go(path + Vector3(4.0, 0.0, -65.8))
	await _try_to_reach(bot, path + Vector3(2.2, 0.0, -65.4))  # between the mine and the launcher
	await _try_to_reach(bot, path + Vector3(0.4, 0.0, -64.6))
	var sky_slider: Node3D = stage.get_node("SkySlider")
	# Rolling onto the launcher and flying takes about half the platform's cycle:
	# leave as it passes overhead and it's back in the middle for the landing.
	# A mine may have kicked the ball onto the launcher already.
	var is_up: Callable = func() -> bool: return ball.global_position.y > path.y + 11.0 and ball.is_on_ground()
	await bot.wait_at(path + Vector3(0.4, 0.0, -64.6), func() -> bool:
		return is_up.call() or absf(sky_slider.global_position.x - path.x) < 0.2 and bot._distance_to(path + Vector3(0.4, 0.0, -64.6)) < 0.7)
	if not is_up.call():
		await bot.go(path + Vector3(0.0, 0.0, -66.0))
	await bot.go(path + Vector3(0.0, 0.0, -76.5))
	_check(ball.global_position.y > path.y + 11.0, "second launcher reaches the top")
	await bot.go(coins[8])
	_check((stage.get_node("Gate3") as SectionGate).is_open and level.coins_collected == 9,
		"third gate opens (%d coins)" % level.coins_collected)
	await bot.go(path + Vector3(0.0, 0.0, -83.0))
	_report("top", level)
	if with_shard:
		await _fetch_shard(level, bot, stage)
		await bot.go(path + Vector3(0.0, 0.0, -85.5))
	# Fast: drop, bends, leap.
	await bot.go(path + Vector3(0.0, 0.0, -90.0))
	var drop: Vector3 = (stage.get_node("BigDrop") as Node3D).global_position
	await bot.dash(drop + Vector3(1.8, 0.0, -12.0), 18.0)
	await bot.dash(drop + Vector3(-1.5, 0.0, -18.5), 18.0)
	await bot.dash(drop + Vector3(1.5, 0.0, -24.0), 18.0)
	await bot.dash(drop + Vector3(0.0, 0.0, -34.0), 24.0)
	_report("bends", level)
	for pipe: String in ["Bend1", "Straight", "Bend2", "LeapRunway"]:
		await _ride_pipe(bot, stage.get_node(pipe), 28.0)
		_report(pipe, level)
	var plaza: Vector3 = (stage.get_node("Plaza") as Node3D).global_position
	await bot.dash(plaza + Vector3(0.0, 0.0, -3.0), 32.0)
	await bot.wait_at(plaza + Vector3(0.0, 0.0, -14.0), func() -> bool:
		return ball.is_on_ground() and ball.linear_velocity.length() < 4.0)
	_report("plaza", level)
	await _enter_bumpers(bot, plaza)
	await bot.go(coins[9])
	await bot.go(plaza + Vector3(0.0, 0.0, -30.0))
	await bot.go(coins[10])
	await bot.go(plaza + Vector3(0.0, 0.0, -30.0))
	var goal_scythe: Vector3 = (stage.get_node("GoalSweeper") as Node3D).global_position
	await _skirt(bot, goal_scythe, coins[11])
	await _skirt(bot, goal_scythe, plaza + Vector3(-4.0, 0.0, -55.0))
	await bot.go((level.get_node("Goal") as Node3D).global_position)
	await bot.dash((level.get_node("Goal") as Node3D).global_position + Vector3(0.0, 0.0, 1.5), 4.0)
	bot.release()
	physics_frame.disconnect(_track_speed.bind(ball))
	_check(bot.falls == 0, "bot never falls out")
	_check(level.coins_collected == 12 and bot.completed == 1,
		"bot collects all coins and clears the stage (%d coins)" % level.coins_collected)
	if with_shard:
		_check(level.is_shard_obtained(), "shard secured")
	print("       cleared with %.1f s of %.0f s left, top speed %.0f m/s"
		% [level.level_timer.time_remaining, level.level_timer.time_limit, _top_speed])
	level.free()
	await process_frame


## The leap can end anywhere around the bumper cluster, and a bumper can knock the
## ball away again: steer around to a gap that leads to the middle, and replan
## from wherever the ball is if a leg takes too long.
func _enter_bumpers(bot: StageBot, plaza: Vector3) -> void:
	var middle: Vector3 = plaza + Vector3(0.0, 0.0, -30.0)
	for _attempt in 5:
		var at: Vector3 = bot._ball.global_position - plaza
		var side: float = 1.0 if at.x > 0.0 else -1.0
		var legs: Array[Vector3] = []
		if at.z < -32.0:  # behind it, near the sweeper
			await _skirt(bot, plaza + Vector3(0.0, 0.0, -44.0), plaza + Vector3(0.0, 0.0, -35.5))
		elif at.z > -27.5 or absf(at.x) > 4.0:  # in front or beside it
			legs = [Vector3(at.x, 0.0, -20.0), Vector3(side * 2.5, 0.0, -21.0), Vector3(side * 2.5, 0.0, -29.0)]
		for leg: Vector3 in legs:
			await _try_to_reach(bot, plaza + leg)
		await _try_to_reach(bot, middle)
		if bot._distance_to(middle) < 0.8:
			return


## Like the bot's go(), but gives up after three seconds instead of failing.
func _try_to_reach(bot: StageBot, point: Vector3) -> bool:
	var ticks: Array[int] = [0]
	await bot.wait_at(point, func() -> bool:
		ticks[0] += 1
		return bot._distance_to(point) < 0.7 or ticks[0] > 180)
	return bot._distance_to(point) < 0.7


## Aims at the centre line a bit ahead of the ball; the bends push it up the
## wall by themselves.
func _ride_pipe(bot: StageBot, pipe: HalfPipe, at_speed: float) -> void:
	var ball: Ball = bot._ball
	var normal_speed: float = bot.speed
	bot.speed = at_speed
	await bot._drive(func() -> Vector3:
		var ahead: float = _distance_along(pipe, ball.global_position) + 9.0
		return pipe.to_global(pipe.centre_line_transform(ahead).origin),
		func() -> bool: return _distance_along(pipe, ball.global_position) > pipe.length - 1.0, null)
	bot.speed = normal_speed


## How far along the pipe's centre line the ball is.
func _distance_along(pipe: HalfPipe, ball_position: Vector3) -> float:
	var best: float = 0.0
	var best_gap: float = INF
	for i in 101:
		var distance: float = pipe.length * i / 100.0
		var gap: float = pipe.to_global(pipe.centre_line_transform(distance).origin).distance_squared_to(ball_position)
		if gap < best_gap:
			best_gap = gap
			best = distance
	return best


## Out over the crumbling tiles and the slider, and back once they've regrown.
func _fetch_shard(level: Level, bot: StageBot, stage: Node) -> void:
	var slider: OscillatingPlatform = stage.get_node("ShardSlider")
	var near_x: float = slider.rest_transform.origin.x
	var bridge: NarrowBridge = stage.get_node("ShardBridge")
	var tiles: Array[Vector3] = []
	for i in range(1, 6):
		tiles.append((stage.get_node("ShardTile%d" % i) as Node3D).global_position)
	var walkway: Array[Vector3] = []
	for i in range(0, 7):
		walkway.append(bridge.to_global(bridge._centre_line_transform(bridge.length * i / 6.0).origin))
	# Around the tower.
	walkway.append(Vector3(21.57, 0.0, -82.4))
	walkway.append(Vector3(32.4, 0.0, -82.4))
	walkway.append((level.get_node("StarShard") as Node3D).global_position)
	var start: Vector3 = tiles[0] + Vector3(-2.2, 0.0, 0.0)
	await bot.go(start)
	# Leave just as the slider gets to its far end, so it's back on arrival.
	await bot.wait_at(start, func() -> bool: return slider.global_position.x < near_x + 5.0)
	await bot.wait_at(start, func() -> bool: return slider.global_position.x > near_x + 5.9)
	for point: Vector3 in tiles:
		await bot.dash(point, 3.5)
	await bot.ride(slider, func() -> bool: return slider.global_position.x > near_x + 5.9)
	bot.speed = 2.5
	for point: Vector3 in walkway:
		await bot.go(point)
	_check(level.shard_held, "shard reached")
	walkway.reverse()
	for point: Vector3 in walkway.slice(0, -1):
		await bot.go(point)
	await bot.wait_for(slider, Vector3(near_x + 6.0, slider.global_position.y, slider.global_position.z), walkway[-2])
	bot.speed = 5.0
	await bot.ride(slider, func() -> bool: return slider.global_position.x < near_x + 0.1)
	tiles.reverse()
	for point: Vector3 in tiles:
		await bot.dash(point, 3.5)
	await bot.go(start)


## The camera is a few metres behind the ball and above it.
func _test_hidden() -> void:
	print("  -- hidden")
	var level: Level = await _open()
	var shard: Vector3 = (level.get_node("StarShard") as Node3D).global_position
	for from: Vector3 in [Vector3(0.0, 3.8, 6.0), Vector3(0.0, 0.0, -12.0), Vector3(-9.0, -10.0, -10.0), Vector3(-9.0, -10.5, -30.0), Vector3(-9.0, -10.5, -55.0),
			Vector3(-9.0, -5.0, -70.0), Vector3(-5.0, -5.0, -80.0), Vector3(-9.0, 0.5, -84.0), Vector3(-5.0, 0.5, -92.0), Vector3(-9.0, 0.5, -98.0),
			Vector3(0.0, 0.5, -94.6), Vector3(9.0, 0.5, -94.6), Vector3(-9.0, -3.0, -112.0), Vector3(-9.0, -12.0, -134.0)] as Array[Vector3]:
		var sight := PhysicsRayQueryParameters3D.create(from, shard, StagePiece.STAGE_LAYER)
		_check(not level.get_world_3d().direct_space_state.intersect_ray(sight).is_empty(), "no shard to be seen from %s" % from)
	level.free()


func _test_flying() -> void:
	print("  -- fly")
	var progress: PlayerProgress = root.get_node(^"GameProgress")
	var chosen: String = progress.selected_character
	progress.selected_character = "pip"
	var level: Level = await _open()
	var bot := StageBot.new(level, self)
	# Where he takes off, where to, and what he must not get past.
	for way: Array in [
			[Vector3(-2.0, 0.0, 1.0), Vector3(-9.0, 0.0, -60.0), -36.0], [Vector3(0.0, 0.0, -3.0), Vector3(-9.0, 0.0, -78.0), -36.0],
			[Vector3(-1.5, -4.0, -15.0), Vector3(-9.0, 0.0, -60.0), -36.0], [Vector3(-9.0, -14.3, -12.0), Vector3(-9.0, 0.0, -60.0), -36.0],
			[Vector3(-9.0, -3.3, -98.0), Vector3(15.0, 0.0, -161.0), -116.0], [Vector3(-9.0, -3.3, -92.0), Vector3(-9.0, 0.0, -137.0), -116.0],
			[Vector3(15.0, -20.5, -161.0), Vector3(51.0, 0.0, -230.0), -205.0], [Vector3(24.0, -20.5, -161.0), Vector3(51.0, 0.0, -230.0), -205.0]]:
		for aside: float in [-5.0, 0.0, 5.0]:
			for delay: float in [0.0, 0.3]:
				var landed: Vector3 = await bot.fly(way[0], (way[1] as Vector3) + Vector3(aside, 0.0, 0.0), delay)
				if landed != Vector3.INF and landed.z < way[2]:
					_check(false, "from %s to %s, %.0f aside, he lands at %s" % [way[0], way[1], aside, landed])
	_check(_failures == 0, "Pip can't fly past the landmarks")
	progress.selected_character = chosen
	level.free()


## Goes to a point out of a scythe's reach by way of the corners around it, never
## through the middle. Starts over when the scythe has shoved the ball elsewhere.
func _skirt(bot: StageBot, scythe: Vector3, point: Vector3) -> void:
	for _attempt in 5:
		var from: Vector3 = bot._ball.global_position - scythe
		var to: Vector3 = point - scythe
		var turn: float = wrapf(atan2(to.z, to.x) - atan2(from.z, from.x), -PI, PI)
		var at: float = atan2(from.z, from.x)
		var reached: bool = true
		for corner: int in 4:
			# The corners between here and there, in the order they come.
			var next: float = (floorf((at - PI * 0.25) / (PI * 0.5)) + 1.0) * PI * 0.5 + PI * 0.25
			if turn < 0.0:
				next = (ceilf((at - PI * 0.25) / (PI * 0.5)) - 1.0) * PI * 0.5 + PI * 0.25
			if absf(next - at) >= absf(turn) or not reached:
				break
			turn -= next - at
			at = next
			reached = await _try_to_reach(bot, scythe + Vector3(cos(next), 0.0, sin(next)) * 8.4 * sqrt(2.0))
		if reached and await _try_to_reach(bot, point):
			return


## True just after the sweeper's bar went over a point.
func _bar_just_passed(sweeper: Node3D, point: Vector3) -> bool:
	var to_point: Vector3 = sweeper.to_local(point) * Vector3(1.0, 0.0, 1.0)
	var bar_angle: float = fposmod(atan2(-to_point.z, to_point.x), PI)  # the bar has two arms
	var spin: float = signf((sweeper as RotatingPlatform).degrees_per_second)
	return fposmod(-bar_angle * spin, PI) > 0.35 and fposmod(-bar_angle * spin, PI) < 0.6


func _report(place: String, level: Level) -> void:
	print("       %-15s %.1f s left, %.0f m/s, HP %d, %s" % [place, level.level_timer.time_remaining,
		level.ball.linear_velocity.length(), level.health, level.ball.global_position.snappedf(0.1)])


func _track_speed(ball: Ball) -> void:
	_top_speed = maxf(_top_speed, ball.linear_velocity.length())


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
