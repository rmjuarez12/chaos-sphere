extends SceneTree
## Headless check for World 3's fourth stage: up through a ruined temple, past
## rolling boulders and over floors that give way. A bot clears it three times
## without falling or being hit: with every coin, by way of the shard, and in Time
## Attack. Also checks that a coin left behind can still be reached, that nothing
## cuts into anything else, and that Pip can't fly past a whole section.
## Run: godot --headless --path . --script res://tests/test_jungle_04.gd
## Add "-- coins", "-- shard", "-- time", "-- back", "-- clash", "-- fly" or "-- thrown0"
## (to 2) to run just some of them, and "log" to see where each flight lands.

const StageBot := preload("res://tests/stage_bot.gd")
const STAGE_PATH := "res://scenes/levels/jungle_04.tscn"

enum Way { COINS, SHARD, TIME_ATTACK }

## Where each part of the way begins.
const PARTS: Array[Vector3] = [Vector3(-2.5, 0.0, 5.0), Vector3(-2.5, 0.0, -8.0), Vector3(37.5, 5.0, -24.0),
	Vector3(-3.0, 10.0, -30.0), Vector3(4.7, 10.0, -76.0), Vector3(12.0, 16.2, -118.5), Vector3(23.0, 16.2, -118.5),
	Vector3(18.0, 21.8, -163.0)]

var _failures: int = 0
var _level: Level
var _bot: StageBot


func _initialize() -> void:
	await StageBot.choose_character(self)
	await process_frame
	var only: PackedStringArray = OS.get_cmdline_user_args()
	var tests: Dictionary[String, Callable] = {
		"coins": _play.bind(Way.COINS), "shard": _play.bind(Way.SHARD), "time": _play.bind(Way.TIME_ATTACK),
		"back": _test_way_back, "clash": _test_clashes, "fly": _test_flying,
		"tossA": _test_toss.bind("ABoulders"), "tossB": _test_toss.bind("BBoulders"), "tossC": _test_toss.bind("CBoulders"),
		"tossC1": _test_toss.bind("CBoulders1"), "tossD": _test_toss.bind("DBoulders"),
	}
	var chosen: Array = tests.keys().filter(func(n: String) -> bool: return only.has(n))
	for test: String in tests.keys() if chosen.is_empty() else chosen:
		await tests[test].call()
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _play(way: Way) -> void:
	print("  -- %s" % ["every coin", "with the shard", "Time Attack"][way])
	var is_time_attack: bool = way == Way.TIME_ATTACK
	await _open(is_time_attack)
	if is_time_attack:
		_check(_level.get_coins_total() == 0 and not _level.has_shard(), "no coins or shard")
	else:
		var gate: SectionGate = _level.get_node("Stage/Gate")
		_check(_level.get_coins_total() == 20 and _level.has_shard(), "20 coins and a shard")
		_check(not gate.is_open and gate.section.get_child_count() == 8 and (_level.get_node("Stage/Checkpoint") as Checkpoint).is_locked, "8 coins open the gate before the checkpoint")
		var second: SectionGate = _level.get_node("Stage/GateB")
		_check(not second.is_open and second.section.get_child_count() == 7 and (_level.get_node("Stage/CheckpointB") as Checkpoint).is_locked, "7 more open the second one")
	await _up_the_outside()
	_note("gate")
	if not is_time_attack:
		_check((_level.get_node("Stage/Gate") as SectionGate).is_open, "the gate opens%s" % _missed_coins())
	await _through_the_hall(way)
	_note("hall")
	await _to_the_goal(is_time_attack)
	_bot.release()
	_note("goal")
	_check(_bot.falls == 0, "bot never falls out")
	_check(_level.damage_taken == 0, "or gets hurt (%d damage)" % _level.damage_taken)
	_check(_bot.completed == 1 and _level.coins_collected == _level.get_coins_total(), "bot clears the stage (%d coins)%s" % [_level.coins_collected, _missed_coins()])
	if way == Way.SHARD:
		_check(_level.is_shard_obtained(), "shard secured")
	if not is_time_attack:
		var timer: LevelTimer = _level.level_timer
		_check(timer.time_remaining > timer.time_limit * 0.4, "with time to spare (%.0f of %.0f s)" % [timer.time_remaining, timer.time_limit])
	await _close()


func _up_the_outside() -> void:
	await _bot.go(Vector3(-2.5, 0.0, -4.0))
	await _up_the_ramp("A")
	await _bot.dash(_at("Terrace", 0.0, 1.0), 5.0)
	await _bot.go(_at("Terrace", 0.0, 5.5))
	await _bot.go(_at("Terrace", 0.0, 9.8))
	await _up_the_ramp("B")
	await _bot.dash(_at("Porch", 0.0, 1.0), 5.0)
	await _bot.go(_at("Porch", 0.0, 2.0))


func _through_the_hall(way: Way) -> void:
	var has_coins: bool = way != Way.TIME_ATTACK
	await _bot.go(_at("Porch", 0.0, 9.0))
	await _bot.go(_at("HallStart", 0.0, 1.8))
	if way == Way.SHARD:
		await _to_the_shard()
	await _bot.go(_at("HallStart", 0.0, 3.0))
	await _bot.dash(_at("Island", 0.0, 1.0), 6.0)
	if has_coins:
		await _bot.go(_at("Island", 2.0, 3.5))
	await _past_log("Log", _at("Island", 0.0, 6.0), _at("HallEnd", 0.0, 1.0))
	if has_coins:
		await _bot.go(_at("HallEnd", -1.6, 4.4))
	await _bot.go(_at("HallEnd", 1.8, 3.0))
	# Two lanes: always up the one that's free, seen from where it will be then.
	await _bot.wait_at(_at("HallEnd", 1.8, 3.0), func() -> bool:
		return (_level.get_node("Stage/CBoulders") as BoulderRun).get_time_since_pass(45.0) < 0.4)
	for step: Array in ([[7.0, 2.35], [16.0, -2.35], [25.0, 2.35], [34.0, 2.35]] if has_coins else [[34.0, 0.0]]):
		await _up_the_lanes(step[0], step[1], has_coins)
	if has_coins:
		await _bot.dash(_at("CTop", 3.6, 4.5), 5.0)
	await _bot.dash(_at("Gallery", 0.0, 0.5), 5.0)
	await _bot.go(_at("Gallery", 0.0, 2.0))
	if has_coins:
		_check((_level.get_node("Stage/GateB") as SectionGate).is_open, "the second gate opens%s" % _missed_coins())


## Along the narrow walls behind the front of the hall, and back the same way.
func _to_the_shard() -> void:
	_check(_is_shard_out_of_sight(), "the shard can't be seen from the hall")
	var usual_speed: float = _bot.speed
	_bot.speed = 3.5
	await _bot.settle(_at("ShardWalk", 0.0, -1.2))
	await _bot.go(_at("ShardWalk", 0.0, 6.0))
	await _bot.settle(_at("ShardRest", 0.0, 1.5))
	await _bot.dash(_at("ShardCorner", 0.0, 0.8), 4.0)
	await _bot.settle(_at("ShardCorner", 0.0, 1.6))
	await _bot.go(_at("ShardWalkB", 0.0, 3.0))
	await _bot.settle(_at("ShardWalkB", 0.0, 5.5))
	await _bot.dash(_at("ShardWalkC", 0.0, 1.0), 4.0)
	await _bot.go((_level.get_node("StarShard") as Node3D).global_position)
	_check(_level.shard_held, "along the narrow walls to the shard")
	await _bot.settle(_at("ShardFloor", 0.0, 1.0))
	await _bot.settle(_at("ShardWalkC", 0.0, 1.5))
	await _bot.dash(_at("ShardWalkB", 0.0, 5.5), 4.0)
	await _bot.go(_at("ShardWalkB", 0.0, 2.0))
	await _bot.settle(_at("ShardCorner", 0.0, 1.6))
	await _bot.dash(_at("ShardRest", 0.0, 2.0), 4.0)
	await _bot.settle(_at("ShardRest", 0.0, 1.5))
	await _bot.go(_at("ShardWalk", 0.0, 6.0))
	await _bot.go(_at("ShardWalk", 0.0, -1.5))
	_bot.speed = usual_speed


func _is_shard_out_of_sight() -> bool:
	var shard: Vector3 = (_level.get_node("StarShard") as Node3D).global_position
	for place: Vector3 in [_at("Porch", 0.0, 9.0), _at("HallStart", 0.0, 3.0), _at("Island", -2.0, 3.5), _at("HallEnd", 0.0, 3.0), _at("CRamp", 0.0, 3.0)]:
		# From where the camera is, a bit above and behind the ball.
		var sight := PhysicsRayQueryParameters3D.create(place + Vector3(0.0, 3.5, 5.0), shard, StagePiece.STAGE_LAYER)
		if _level.get_world_3d().direct_space_state.intersect_ray(sight).is_empty():
			return false
	return true


func _to_the_goal(is_time_attack: bool) -> void:
	await _bot.go(_at("Gallery", 0.0, 10.8))
	await _up_the_ramp("D")
	await _bot.dash(_at("Ledge", 0.0, 1.0), 5.0)
	await _bot.go(_at("Ledge", 0.0, 2.0))
	await _past_log("LogB", _at("Ledge", 0.0, 3.5), _at("Rest", 0.0, 1.0))
	if not is_time_attack:
		await _bot.go(_at("Rest", -1.8, 3.0))
	await _bot.go(_at("Rest", 0.0, 4.0))
	await _bot.dash(_at("Top", 0.0, 1.0), 7.0)
	var goal: Node3D = _level.get_node("Goal")
	await _bot.go(goal.global_position + goal.global_basis.z * 2.5)
	await _bot.go(goal.global_position)


## From next to its lower end from alcove to alcove, whenever a boulder has just
## gone by. The coins are in there.
func _up_the_ramp(run_name: String) -> void:
	var boulders: BoulderRun = _level.get_node("Stage/%sBoulders" % run_name)
	var foot: Node3D = _level.get_node("Stage/%sFoot" % run_name)
	var alcoves: Array[Node3D] = []
	for i: int in range(1, 4):
		var alcove: Node3D = _level.get_node_or_null("Stage/%sAlcove%d" % [run_name, i])
		if alcove != null:
			alcoves.append(alcove)
	if OS.get_cmdline_user_args().has("log"):
		boulders.struck.connect(func(ball: Ball) -> void:
			print("       hit on %s at %s, boulder %.1f s" % [run_name, foot.to_local(ball.global_position), boulders.get_time_to_pass(-boulders.to_local(ball.global_position).z)]))
	var stops: Array[Vector3] = [_level.ball.global_position]
	for alcove: Node3D in alcoves:
		stops.append(alcove.global_transform * Vector3(0.0, 0.0, 0.85 if alcove is CrumblingTile else -1.0))
	# And out at the top, around the corner.
	stops.append(_at(run_name + "Top", 1.3 if run_name == "B" else -1.3, 3.2))
	for i: int in range(1, stops.size()):
		var is_last: bool = i == stops.size() - 1
		var from: Vector3 = foot.to_local(stops[i - 1])
		var to: Vector3 = foot.to_local(stops[i])
		var needed: float = 0.2 + absf(to.z - from.z) / 4.0 if is_last else 1.6 + absf(to.z - from.z) / 3.2
		var place: float = -boulders.to_local(stops[i]).z
		# The ball mustn't meet the next one on the way up, nor be too early for the last.
		await _bot.wait_at(stops[i - 1], func() -> bool:
			var here: float = -boulders.to_local(_level.ball.global_position).z
			return boulders.get_time_since_pass(here + 3.4) < 0.5 * boulders.interval and boulders.get_time_to_pass(place) > needed)
		if OS.get_cmdline_user_args().has("log"):
			print("       %s%d leaves, needs %.1f s, next boulder in %.1f s" % [run_name, i, needed, boulders.get_time_to_pass(place)])
		var left_at: int = Engine.get_physics_frames()
		if i == 1:
			await _bot.dash(foot.global_transform * Vector3(0.0, 0.0, -4.8), 5.0)
		else:
			await _bot.dash(foot.global_transform * Vector3(from.x * 0.15, 0.0, from.z - 1.6), 5.0)
		if is_last:
			await _bot.dash(stops[i], 5.0)
		else:
			await _bot.dash(foot.global_transform * Vector3(0.0, 0.0, to.z + 0.6), 6.5)
			await _bot.dash(stops[i], 4.0)
		if OS.get_cmdline_user_args().has("log"):
			print("       took %.1f s, next boulder in %.1f s" % [(Engine.get_physics_frames() - left_at) / 60.0, boulders.get_time_to_pass(place)])


## Up the ramp with two lanes, in the one without a boulder nearby.
func _up_the_lanes(until: float, coin_lane: float, has_coin: bool) -> void:
	var ramp: Node3D = _level.get_node("Stage/CRamp")
	var runs: Array[BoulderRun] = [_level.get_node("Stage/CBoulders"), _level.get_node("Stage/CBoulders1")]
	var target: Callable = func() -> Vector3:
		var at: Vector3 = ramp.to_local(_level.ball.global_position)
		var from_top: float = -runs[0].to_local(_level.ball.global_position).z
		# The one whose next boulder comes later. One counts until it's 3 m behind.
		var left: float = runs[0].get_time_to_pass(from_top + 3.0)
		var right: float = runs[1].get_time_to_pass(from_top + 3.0)
		var lane: float = -2.35 if left > right else 2.35
		if has_coin and (left if coin_lane < 0.0 else right) > 3.0:
			lane = coin_lane
		return ramp.global_transform * Vector3(lane, 0.0, maxf(at.z - 5.0, -until - 0.6))
	await _bot.follow(target, func() -> bool:
		var at: Vector3 = ramp.to_local(_level.ball.global_position)
		return -at.z > until - 0.5 and (not has_coin or absf(at.x - coin_lane) < 1.0))


## Waits until the log will be out of the way in the middle of the path.
func _past_log(log_name: String, before: Vector3, behind: Vector3) -> void:
	var swinging: SwingingLog = _level.get_node("Stage/" + log_name)
	var there: float = _flat_distance(before, swinging.global_position)
	await _bot.wait_at(before, func() -> bool:
		if not _is_near(before, 0.6) or _level.ball.linear_velocity.length() > 1.0:
			return false
		for i: int in 8:
			if absf(swinging.get_offset(0.35 + (there - 2.4) / 5.0 + i * 0.12)) < 1.75:
				return false
		return true)
	await _bot.dash(behind, 6.5)
	await _bot.go(behind)


## Back over the floor that gave way, for a coin left behind there.
func _test_way_back() -> void:
	print("  -- the ways back")
	await _open(true)
	await _put_ball(_at("HallEnd", 0.0, 2.0) + Vector3.UP * 0.8)
	await _past_log("Log", _at("HallEnd", 0.0, 1.0), _at("Island", 0.0, 6.0))
	await _bot.go(_at("Island", 0.0, 1.0))
	await _bot.dash(_at("HallStart", 0.0, 4.0), 6.0)
	await _bot.go(_at("HallStart", 0.0, 3.0))
	_check(_bot.falls == 0 and _is_near(_at("HallStart", 0.0, 3.0)), "back through the hall")
	await _put_ball(_at("BTop", 0.0, 4.5) + Vector3.UP * 0.8)
	await _bot.go(_at("BTop", 1.5, 4.5))
	_check(_bot.falls == 0, "and onto the ramp")
	await _close()


## Whatever holds something up may touch it. Apart from that no log, branch,
## trunk, leaf or plant cuts into another part.
func _test_clashes() -> void:
	print("  -- clashes")
	await _open(true)
	for _i in 3:
		await physics_frame
	var found: PackedStringArray = []
	for piece: Node in _level.get_node("Stage").get_children():
		if piece is not JungleTree and piece is not StoneMouth and piece is not CrumblingTile and piece is not SnappingPlant and not piece.name.begins_with("Wall") and not piece.name.begins_with("Front"):
			continue
		for shape: Node in piece.get_children():
			if shape is not CollisionShape3D:
				continue
			var query := PhysicsShapeQueryParameters3D.new()
			query.shape = (shape as CollisionShape3D).shape
			query.transform = (shape as CollisionShape3D).global_transform
			query.collision_mask = StagePiece.STAGE_LAYER
			query.exclude = [(piece as CollisionObject3D).get_rid()]
			for hit: Dictionary in _level.get_world_3d().direct_space_state.intersect_shape(query):
				var other: Node = hit["collider"]
				var pair: String = "%s + %s" % [piece.name, other.name if other.get_parent() == _level.get_node("Stage") else "%s/%s" % [other.get_parent().name, other.name]]
				if not _may_touch(piece, other) and not found.has(pair):
					found.append(pair)
					if piece is DroopingLeaf:
						print("       ", pair, _level.get_world_3d().direct_space_state.collide_shape(query), piece.global_position)
	_check(found.is_empty(), "nothing cuts into anything else")
	for pair: String in found:
		print("       " + pair)
	await _close()


func _may_touch(piece: Node, other: Node) -> bool:
	if piece is JungleTree:
		return other is JungleTree
	if piece is StoneMouth:
		return other.get_parent() is BoulderRun or other is NarrowBridge or other is StoneMouth or other is GuardRail
	if piece is CrumblingTile:
		return other is GuardRail or other is Slope
	# Carved and painted by the people of the serpent.
	return other is NarrowBridge or other is WallPainting or other is StoneSerpent or piece.is_ancestor_of(other)


## Pip leaves each part at speed, tilting all the way toward a later one with the
## wind at the best moment. Landing on the way is fine, but not a whole part on.
func _test_flying() -> void:
	print("  -- Pip flying")
	var progress: PlayerProgress = root.get_node(^"GameProgress")
	var chosen: String = progress.selected_character
	progress.selected_character = "pip"
	await _open(true)
	for mushroom: Node in _level.find_children("Mushroom*", "StaticBody3D", true, false):
		mushroom.queue_free()  # only the layout counts here
	var goal: Vector3 = (_level.get_node("Goal") as Node3D).global_position
	for i in PARTS.size():
		var furthest: int = i
		var nearest_goal: float = INF
		for target: int in range(i + 1, PARTS.size() + 1):
			var to: Vector3 = goal if target == PARTS.size() else PARTS[target]
			for delay: float in [0.0, 0.4]:
				var landed: Vector3 = await _fly(PARTS[i], to, delay)
				if OS.get_cmdline_user_args().has("log"):
					print("       %s to %d: %s" % [PARTS[i], target, landed - PARTS[i]])
				if landed == Vector3.INF:
					continue
				if landed.y > goal.y - 1.5:  # the tree's top is right above everything else
					nearest_goal = minf(nearest_goal, _flat_distance(landed, goal))
				for part: int in range(furthest + 1, PARTS.size()):
					if landed.y > PARTS[part].y - 0.2 and _flat_distance(landed, PARTS[part]) < 12.0:
						furthest = part
		_check(furthest <= i + 1, "from %s he gets no further than %s" % [PARTS[i], PARTS[furthest]])
		if i < PARTS.size() - 2:
			_check(nearest_goal > 15.0, "and nowhere near the goal")
	progress.selected_character = chosen
	await _close()


func _fly(from: Vector3, to: Vector3, delay: float) -> Vector3:
	var ball: Ball = _level.ball
	var way: Vector3 = ((to - from) * Vector3(1.0, 0.0, 1.0)).normalized()
	var power: CharacterPower = (ball.get_node("Handling") as CharacterHandling).power
	_level.tilt_controller.input_enabled = false
	ball.reset_to(Transform3D(Basis.IDENTITY, from + Vector3.UP * 0.7))
	await ball.teleported
	_press(false)
	power.reset()
	ball.linear_velocity = way * 14.0 + Vector3.UP * 1.0
	for i in 400:
		if i == int(delay * 60.0) + 2:
			_press(true)
		ball.set_gravity_direction(Vector3.DOWN.rotated(Vector3.UP.cross(way).normalized(), -deg_to_rad(23.0)))
		await physics_frame
		if ball.global_position.y < from.y - 3.0:
			break
		if i > 60 + int(delay * 60.0) and ball.is_on_ground():
			_press(false)
			return ball.global_position + Vector3.DOWN * ball.ball_radius
	_press(false)
	return Vector3.INF


## Whoever is hit by a boulder, anywhere on its way, is out of the stage: not even Pip,
## who calls the wind all the time, lands anywhere, wherever he steers.
func _test_toss(run_name: String) -> void:
	print("  -- hit by %s" % run_name)
	var progress: PlayerProgress = root.get_node(^"GameProgress")
	var chosen: String = progress.selected_character
	progress.selected_character = "pip"
	await _open(false)
	_level.fall_damage = 0
	_level.fire_damage = 0
	_level.respawn_sequence = null
	_level.fall_respawn_delay = 0.1
	_level.tilt_controller.input_enabled = false
	var run: BoulderRun = _level.get_node("Stage/" + run_name)
	var way: float = run.top_length + run.ramp_length * cos(deg_to_rad(run.ramp_degrees)) + run.foot_length
	var hits: Array[int] = [0]
	run.struck.connect(func(_b: Ball) -> void: hits[0] += 1)
	var saved: PackedStringArray = []
	var tries: int = 0
	# Back, not at all, further away, and along the ramp.
	for steer: Vector2 in [Vector2.LEFT, Vector2.ZERO, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		for along: float in [1.0, 3.5, 6.0, way * 0.35, way * 0.6, way - 9.0, way - 6.0, way - 3.0]:
			for aside: float in [-1.6, 0.0, 1.6]:
				tries += 1
				var landed: String = await _get_hit(run, along, aside, steer, hits)
				if not landed.is_empty():
					saved.append("%.0f m, %.1f m aside, steering %s: %s" % [along, aside, steer, landed])
	_check(hits[0] == tries, "%d hits (of %d)" % [hits[0], tries])
	_check(saved.is_empty(), "every one of them throws him out of the stage")
	for line: String in saved:
		print("       " + line)
	progress.selected_character = chosen
	await _close()


## Where he landed, or nothing if he fell out.
func _get_hit(run: BoulderRun, along: float, aside: float, steer: Vector2, hits: Array[int]) -> String:
	var ball: Ball = _level.ball
	for _i in 300:
		if _level.state == Level.State.PLAYING and not ball.freeze:
			break
		await physics_frame
	var before: int = hits[0]
	# A boulder is about to be there.
	run._time += run.get_time_to_pass(along) - 0.5
	await physics_frame
	var floor_y: float = run._place_at((along + BoulderRun.HIDDEN) / run.speed).y - run.radius
	ball.reset_to(Transform3D(Basis.IDENTITY, run.global_transform * Vector3(aside, floor_y + 0.7, -along)))
	await ball.teleported
	ball.set_gravity_direction(Vector3.DOWN)
	for i in 60:
		if hits[0] > before:
			break
		ball.linear_velocity = Vector3(0.0, ball.linear_velocity.y, 0.0)
		await physics_frame
	if hits[0] == before:
		return "never hit"
	var toward: Vector3 = run.global_basis.x.normalized() * run.fling_side * steer.x + run.global_basis.z.normalized() * steer.y
	ball.set_gravity_direction((Vector3.DOWN + toward * tan(deg_to_rad(23.0))).normalized())
	var result: String = "still in the air"
	for i in 360:
		if i % 20 == 5:
			_press(true)
		elif i % 20 == 15:
			_press(false)
		await physics_frame
		if _level.state != Level.State.PLAYING:
			result = ""
			break
		if i > 10 and ball.is_on_ground():
			result = "on the ground at %s" % ball.global_position.snappedf(0.1)
			break
	if result == "still in the air":
		result += " at %s" % ball.global_position.snappedf(0.1)
	_press(false)
	ball.set_gravity_direction(Vector3.DOWN)
	if not result.is_empty():
		_level.respawn_ball()
	return result


func _press(pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = &"power"
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _open(time_attack: bool) -> void:
	(root.get_node(^"GameProgress") as PlayerProgress).is_time_attack = time_attack
	_level = load(STAGE_PATH).instantiate()
	_check(ResourceLoader.exists(_level.next_level_path), "leads on")
	_level.next_level_path = ""  # restart instead, so the test stays here
	_level.goal_sequence.orbit_duration = 0.3
	_level.goal_sequence.float_duration = 0.2
	_level.start_sequence = null
	_level.results_screen = null
	if not time_attack:
		_check("boulders" in _level.intro_dialogue.pages[0] and "alcove" in _level.intro_dialogue.pages[0], "the intro explains the boulders")
	_level.intro_dialogue = null
	_level.time_attack_dialogue = null
	root.add_child(_level)
	for _i in 200:
		if _level.state == Level.State.PLAYING:
			break
		await physics_frame
	_bot = StageBot.new(_level, self)
	for plant: Node in _level.find_children("Plant*", "Area3D", true, false):
		(plant as SnappingPlant).bitten.connect(func(ball: Ball) -> void: print("       bitten by %s at %s" % [plant.name, ball.global_position]))
	_bot.speed = 6.5 if time_attack else 5.0
	if OS.get_cmdline_user_args().has("log"):
		for run: Node in _level.find_children("CBoulders*", "BoulderRun", true, false):
			(run as BoulderRun).struck.connect(func(ball: Ball) -> void: print("       hit on %s at %s" % [run.name, _level.get_node("Stage/CRamp").to_local(ball.global_position)]))


func _close() -> void:
	_bot.release()  # or the next test starts with its tilt still held
	(root.get_node(^"GameProgress") as PlayerProgress).is_time_attack = false
	_level.free()
	for _i in 10:
		await process_frame  # let sounds finish releasing


func _put_ball(at: Vector3) -> void:
	_level.ball.reset_to(Transform3D(Basis.IDENTITY, at))
	await _level.ball.teleported


func _is_near(point: Vector3, distance: float = 1.5) -> bool:
	return _flat_distance(_level.ball.global_position, point) < distance


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return ((a - b) * Vector3(1.0, 0.0, 1.0)).length()


## A place on a piece: how far to the right of its start, and how far along it.
func _at(piece: String, right: float, along: float = 0.0) -> Vector3:
	return (_level.get_node("Stage/" + piece) as Node3D).global_transform * Vector3(right, 0.0, -along)


func _find_coin(number: int) -> Vector3:
	return (_level.get_node("Coins").find_child("Coin%d" % number, true, false) as Node3D).global_position


func _until(condition: Callable) -> void:
	for _i in 300:
		if condition.call():
			return
		await physics_frame


func _through(point: Vector3) -> void:
	await _bot.dash(point, _bot.speed)


func _missed_coins() -> String:
	var missed: Array[Node] = _level.get_node("Coins").find_children("Coin*", "Area3D", true, false).filter(func(c: Node) -> bool:
		return c is Coin and not (c as Coin).is_collected)
	return "" if missed.is_empty() else " (missing %s)" % [missed.map(func(c: Node) -> StringName: return c.name)]


func _note(where: String) -> void:
	print("       %s at %.1f s" % [where, _level.level_timer.elapsed_time])


func _check(condition: bool, label: String) -> void:
	print(("  ok   " if condition else "  FAIL ") + label)
	if not condition:
		_failures += 1
