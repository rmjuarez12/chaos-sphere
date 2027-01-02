extends SceneTree
## Headless check for World 5's second stage: along the top of the fortress walls, under
## fire from cannons that always hit the same places in the same order, and up to the
## high wall by being shot out of one. A bot that only knows the marks on the floor
## clears it three times without being hit or falling: with every coin, by way of the
## shard, and in Time Attack. Also checks the cannons, that a hit never throws the ball
## off the wall, that nobody is hit where they come back, and that Pip can't fly past
## a part.
## Run: godot --headless --path . --script res://tests/test_fortress_02.gd
## Add "-- coins", "-- shard", "-- time", "-- hits", "-- hidden" or "-- fly" to run
## just one of them, and "log" to see where each flight lands.

const StageBot := preload("res://tests/stage_bot.gd")
const STAGE_PATH := "res://scenes/levels/fortress_02.tscn"

enum Way { COINS, SHARD, TIME_ATTACK }

## The parts of the way that are separate from the next one, in order.
const PARTS: PackedStringArray = ["WalkA", "WalkB", "PadB", "Court", "PadD", "PadE", "WalkG", "GoalPad"]

var _failures: int = 0
var _level: Level
var _bot: StageBot
var _watched: Array[FortressCannon] = []
## How far ahead of itself the bot looks, and how close to a mark it dares to be.
const FORESIGHT: float = 2.2
const RESPECT: float = 0.8


func _initialize() -> void:
	await StageBot.choose_character(self)
	await process_frame
	var only: PackedStringArray = OS.get_cmdline_user_args()
	var names: Array[String] = ["coins", "shard", "time"]
	var chosen: Array[String] = names.filter(func(n: String) -> bool: return only.has(n))
	var plays_all: bool = chosen.is_empty() and not only.has("hits") and not only.has("fly") and not only.has("hidden")
	for way: String in names if plays_all else chosen:
		await _play(names.find(way) as Way)
	if plays_all or only.has("hits"):
		await _test_hits()
		await _test_shield()
	if plays_all or only.has("hidden"):
		await _test_hidden()
	if plays_all or only.has("fly"):
		await _test_flying()
	print("RESULT: %s (%d failure(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _play(way: Way) -> void:
	print("  -- %s" % ["every coin", "with the shard", "Time Attack"][way])
	var is_time_attack: bool = way == Way.TIME_ATTACK
	await _open(is_time_attack)
	for cannon: FortressCannon in _cannons():
		cannon.struck.connect(func(_b: Ball) -> void: print("       hit by %s at %s" % [cannon.name, _level.ball.global_position]))
	if is_time_attack:
		_check(_level.get_coins_total() == 0 and not _level.has_shard(), "no coins or shard")
	else:
		_check(_level.get_coins_total() == 15 and _level.has_shard(), "15 coins and a shard")
	# Behind the barrage.
	await _sneak(_coin(1, _at("WalkA", 0.0, 24.0)))
	await _sneak(_coin(2, _at("WalkA", 0.0, 36.0)))
	await _sneak(_at("WalkA", 0.0, 44.0))
	await _bot.go(_at("Passage1", 0.0, 4.5))
	await _through(_coin(3, _at("RampA", 0.0, 11.0)))
	await _bot.go(_at("WalkB", 0.0, 1.5))
	await _sneak(_coin(4, _at("WalkB", 0.0, 15.0)))
	await _sneak(_coin(5, _at("WalkB", 0.0, 36.0)))
	await _sneak(_at("PadB", 0.0, 2.0))
	_note("first gate%s" % ("" if is_time_attack or (_level.get_node("Stage/GateOne") as SectionGate).is_open else " CLOSED"))
	# Up the ramp, and against the plate's clock.
	await _bot.go(_at("Passage2", 0.0, 2.5))
	await _sneak(_coin(6, _at("RampB", 0.0, 11.0)))
	await _sneak(_coin(7, _at("RampB", 0.0, 20.0)))
	await _sneak(_at("Court", 0.0, 3.0))
	if way == Way.SHARD:
		await _to_the_shard()
	await _sneak(_at("PlateC", 0.0))
	await _sneak(_coin(8, _at("Court", 3.0, 14.0)))
	await _sneak(_at("Court", -4.5, 18.0))
	await _sneak(_at("Court", -4.5, 23.0))
	await _sneak(_coin(9, _at("Court", -3.0, 29.0)))
	await _sneak(_at("Court", 0.0, 32.0))
	await _bot.go(_at("PadD", 0.0, 2.0))
	_check((_level.get_node("Stage/GateC") as Portcullis).is_passed, "through the gate in time (%.1f s left)" % (_level.get_node("Stage/PlateC") as PressurePlate).time_left)
	if not is_time_attack:
		await _bot.go(_at("Court", 0.0, 32.0))
		await _bot.go(_coin(10, Vector3.ZERO))
		await _bot.go(_at("Court", 0.0, 32.0))
		await _bot.go(_at("Passage3", 0.0, 4.5))
	_note("second gate")
	# Out of the big cannon.
	await _bot.go(_at("PadD", 0.0, 10.5))
	await _bot.wait_at(_at("PadD", 0.0, 15.0), func() -> bool: return _level.ball.freeze)
	_check(_level.ball.freeze, "the big cannon swallows the ball")
	_bot.release()
	await _wait(270)
	_check(_flat_distance(_level.ball.global_position, _at("PadE", 0.0, 7.0)) < 4.0 and _level.ball.global_position.y > _at("PadE", 0.0).y, "and shoots it onto the high wall")
	_note("shot")
	await _bot.go(_at("PadE", 0.0, 18.0))
	await _through(_coin(11, _at("RampD", 0.0, 9.0)))
	await _bot.go(_at("Passage4", 0.0, 4.5))
	await _sneak(_coin(12, _at("WalkG", 0.0, 14.0)))
	await _sneak(_coin(13, _at("WalkG", 0.0, 30.0)))
	await _sneak(_at("WalkG", 0.0, 42.0))
	await _sneak(_at("RampE", 0.0, 1.0))
	await _sneak(_coin(14, _at("RampE", 0.0, 13.0)))
	await _sneak(_coin(15, _at("GoalPad", 0.0, 8.0)))
	var goal: Vector3 = (_level.get_node("Goal") as Node3D).global_position
	await _bot.go(goal + Vector3(-2.5, 0.0, 0.0))
	await _bot.go(goal)
	_bot.release()
	_note("goal")
	_check(_bot.falls == 0 and _level.damage_taken == 0, "bot never falls out or is hit (%d falls, %d damage)" % [_bot.falls, _level.damage_taken])
	_check(_bot.completed == 1 and _level.coins_collected == _level.get_coins_total(), "bot clears the stage (%d coins)%s" % [_level.coins_collected, _missed_coins()])
	if way == Way.SHARD:
		_check(_level.is_shard_obtained(), "shard secured")
	if not is_time_attack:
		var timer: LevelTimer = _level.level_timer
		_check(timer.time_remaining > timer.time_limit * 0.4, "with time to spare (%.0f of %.0f s)" % [timer.time_remaining, timer.time_limit])
	await _close()


func _to_the_shard() -> void:
	var speed: float = _bot.speed
	await _bot.go(_at("Court", -5.5, 9.0))
	_bot.speed = 3.0
	await _bot.go(_at("ShardLedge", 0.0, 0.5))
	await _bot.go(_at("ShardLedge", 0.0, 9.0))
	await _bot.wait_at(_at("ShardPad", 0.0, 5.0), func() -> bool: return _level.ball.freeze)
	_bot.release()
	await _wait(270)
	_check(_flat_distance(_level.ball.global_position, _at("ShardFloor", 0.0)) < 8.0 and _level.ball.global_position.y > _at("ShardFloor", 0.0).y, "the small cannon hits the tower")
	await _bot.go((_level.get_node("StarShard") as Node3D).global_position)
	_check(_level.shard_held, "with the shard")
	await _bot.go(_at("ReturnCannon", 0.0, -3.0))
	await _bot.wait_at(_at("ReturnCannon", 0.0, 2.0), func() -> bool: return _level.ball.freeze)
	_bot.release()
	await _wait(290)
	_check(_flat_distance(_level.ball.global_position, _at("Court", -2.0, 6.0)) < 5.0, "another one brings it back to the court")
	_bot.speed = speed


## Rolls to a place like someone who watches the marks: every moment it picks the way
## and speed that get it closest without being where something lands.
func _sneak(goal: Vector3) -> void:
	var usual: float = _bot.speed
	_watched = _cannons()
	await _bot.follow(func() -> Vector3: return _pick_way(goal, usual),
		func() -> bool: return _flat_distance(_level.ball.global_position, goal) < 0.8)
	_bot.speed = usual


func _pick_way(goal: Vector3, usual: float) -> Vector3:
	var from: Vector3 = _level.ball.global_position
	var ahead: Vector3 = (goal - from) * Vector3(1.0, 0.0, 1.0)
	var velocity: Vector3 = _level.ball.linear_velocity * Vector3(1.0, 0.0, 1.0)
	var threats: Array[Vector4] = _find_threats(from)
	if threats.is_empty():
		_bot.speed = usual
		return goal + ahead.normalized() * 1.5
	var best: Vector3 = from
	var best_score: float = -INF
	var best_speed: float = 0.0
	for turn: int in range(-7, 8):
		var way: Vector3 = ahead.normalized().rotated(Vector3.UP, deg_to_rad(turn * 25.0))
		for pace: float in [0.0, 2.0, usual]:
			var reach: float = minf(pace * FORESIGHT, ahead.length()) if turn == 0 else pace * FORESIGHT
			if pace > 0.0 and not _has_floor(from + way * minf(reach, 2.0)):
				continue
			var risk: float = _risk(from, velocity, way * pace, reach, threats)
			var score: float = -risk * 100.0 - (from + way * minf(reach, 5.0)).distance_to(goal * Vector3(1.0, 0.0, 1.0) + Vector3.UP * from.y)
			if score > best_score:
				best_score = score
				best = goal + way * 1.5 if turn == 0 and pace > 0.0 else from + way * 4.0
				best_speed = pace
	_bot.speed = maxf(best_speed, 0.01)
	return best


## What lands soon and close by: where, when, and how far it reaches.
func _find_threats(from: Vector3) -> Array[Vector4]:
	var threats: Array[Vector4] = []
	for cannon: FortressCannon in _watched:
		for i: int in cannon.targets.size():
			var time: float = cannon.get_time_to_hit(i)
			var spot: Vector3 = (cannon.get_parent() as Node3D).to_global(cannon.targets[i])
			if time < FORESIGHT and _flat_distance(spot, from) < 22.0:
				threats.append(Vector4(spot.x, spot.z, time, cannon.blast_radius + RESPECT))
	return threats


## How deep in a mark it would be when that is hit.
func _risk(from: Vector3, velocity: Vector3, wanted: Vector3, reach: float, threats: Array[Vector4]) -> float:
	var worst: float = 0.0
	for threat: Vector4 in threats:
		# It takes a while to change speed.
		var there: Vector3 = from + (wanted * threat.z + (velocity - wanted) * 0.35 * (1.0 - exp(-threat.z / 0.35))).limit_length(maxf(reach, 0.6))
		worst = maxf(worst, threat.w - Vector2(there.x, there.z).distance_to(Vector2(threat.x, threat.y)))
	return worst


func _has_floor(place: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(place + Vector3.UP * 1.5, place + Vector3.DOWN * 3.0, StagePiece.STAGE_LAYER)
	var found: Dictionary = _level.get_world_3d().direct_space_state.intersect_ray(query)
	return not found.is_empty() and not (found["collider"] is CastleWall)


func _cannons() -> Array[FortressCannon]:
	var found: Array[FortressCannon] = []
	for node: Node in _level.find_children("Cannon*", "StaticBody3D", true, false):
		if node is FortressCannon:
			found.append(node as FortressCannon)
	return found


## Whoever stays in a mark is hit, loses HP, and stays on the wall. Nobody who comes back
## to life, or just stands at the start, is.
func _test_hits() -> void:
	print("  -- being hit")
	await _open(false)
	_level.max_health = 1000000
	_level.health = 1000000
	for place: Node3D in [_level.spawn_point, _level.get_node("Stage/CheckpointA"), _level.get_node("Stage/CheckpointB"), _level.get_node("Goal")]:
		_check(_cannons().all(func(c: FortressCannon) -> bool: return c.get_time_to_danger(place.global_position) == INF), "nothing ever hits %s" % place.name)
	for cannon: FortressCannon in _cannons():
		var hits: Array[int] = [0]
		cannon.struck.connect(func(_b: Ball) -> void: hits[0] += 1)
		var wanted: int = 0
		var damage: int = _level.damage_taken
		var falls: int = _bot.falls
		for i: int in cannon.targets.size():
			for way: Vector3 in [Vector3.ZERO, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
				var spot: Vector3 = (cannon.get_parent() as Node3D).to_global(cannon.targets[i]) + way * (cannon.blast_radius - 0.8)
				if not _has_floor(spot):
					continue
				cannon._time = i * cannon.interval + cannon.flight_time - 0.1 + cannon.get_cycle()
				await _put_ball(spot + Vector3.UP * 0.85)
				_level.ball.linear_velocity = way * 7.0  # already on its way out
				wanted += 1
				await _wait(75)
		_check(hits[0] >= wanted and _level.damage_taken - damage >= wanted * _level.fire_damage, "%s hits who stays (%d of %d)" % [cannon.name, hits[0], wanted])
		_check(_bot.falls == falls, "and never throws anyone off the wall (%d falls)" % (_bot.falls - falls))
	# Beside a mark nothing happens.
	var first: FortressCannon = _cannons()[0]
	var before: int = _level.damage_taken
	first._time = first.flight_time - 0.1 + first.get_cycle()
	await _put_ball((first.get_parent() as Node3D).to_global(first.targets[0]) + Vector3.RIGHT * (first.blast_radius + 0.3) + Vector3.UP * 0.8)
	await _wait(30)
	_check(_level.damage_taken == before, "right beside a mark is safe")
	# Taken out of the big cannon by a respawn, it can be used again.
	var big: BallCannon = _level.get_node("Stage/BigCannon")
	await _put_ball(_at("BigCannon", 0.0, 1.0) + Vector3.UP * 0.8)
	await _wait(20)
	_check(big.state != BallCannon.State.READY and _level.ball.freeze, "the big cannon loads")
	await _put_ball(_at("WalkA", 0.0, 3.0) + Vector3.UP * 0.8)
	await _wait(180)
	_check(big.state == BallCannon.State.READY and not _level.ball.freeze and _flat_distance(_level.ball.global_position, _at("WalkA", 0.0, 3.0)) < 2.0, "a respawn in between takes the ball out again")
	await _close()


## Bolt's dash keeps the shots off.
func _test_shield() -> void:
	print("  -- hit in a dash")
	var progress: PlayerProgress = root.get_node(^"GameProgress")
	var chosen: String = progress.selected_character
	progress.selected_character = "bolt"
	await _open(false)
	var cannon: FortressCannon = _cannons()[0]
	for is_shielded: bool in [true, false]:
		var before: int = _level.damage_taken
		cannon._time = cannon.flight_time - 0.1 + cannon.get_cycle()
		await _put_ball((cannon.get_parent() as Node3D).to_global(cannon.targets[0]) + Vector3.UP * 0.85)
		# As if it had just ended there.
		(CharacterHandling.find_power(_level.ball) as ChargePower)._shield_left = 0.5 if is_shielded else 0.0
		await _wait(30)
		_check((_level.damage_taken == before) == is_shielded, "a shot %s" % ("can't hurt him" if is_shielded else "hurts him without it"))
	await _close()
	progress.selected_character = chosen


func _wait(frames: int) -> void:
	for _i in frames:
		await physics_frame


func _test_hidden() -> void:
	print("  -- the shard's hiding place")
	await _open(false)
	var shard: Vector3 = (_level.get_node("StarShard") as Node3D).global_position
	for piece: String in ["WalkA", "Passage1", "RampA", "WalkB", "PadB", "Passage2", "RampB", "Court", "Passage3", "PadD", "PadE", "RampD", "Passage4", "WalkG", "RampE", "GoalPad"]:
		var floor_piece: Node3D = _level.get_node("Stage/" + piece)
		var is_hidden: bool = true
		for across: float in [-0.4, 0.0, 0.4]:
			for along: float in [0.1, 0.5, 0.9]:
				for height: float in [0.5, 3.3]:
					var from: Vector3 = floor_piece.to_global(Vector3(across * float(floor_piece.get("width")), height, -along * float(floor_piece.get("length"))))
					var up: float = tan(deg_to_rad(float(floor_piece.get("angle_degrees")))) if floor_piece is Slope else 0.0
					from.y += up * along * float(floor_piece.get("length"))
					var sight := PhysicsRayQueryParameters3D.create(from, shard, StagePiece.STAGE_LAYER)
					if _level.get_world_3d().direct_space_state.intersect_ray(sight).is_empty():
						is_hidden = false
						print("       seen from %s" % from)
		_check(is_hidden, "no shard to be seen from %s" % piece)
	await _close()


## Pip leaves each part at speed, tilting all the way toward a later one with the
## wind at the best moment. Landing on the way is fine, but not a whole part on.
func _test_flying() -> void:
	print("  -- Pip flying")
	var progress: PlayerProgress = root.get_node(^"GameProgress")
	var chosen: String = progress.selected_character
	progress.selected_character = "pip"
	await _open(true)
	for cannon: FortressCannon in _cannons():
		cannon.queue_free()  # only the layout counts here
	var goal: Vector3 = (_level.get_node("Goal") as Node3D).global_position
	for i in PARTS.size():
		var furthest: int = i
		var nearest_goal: float = INF
		for target: int in range(i + 1, PARTS.size() + 1):
			var to: Vector3 = goal if target == PARTS.size() else _at(PARTS[target], 0.0, 5.0)
			for delay: float in [0.0, 0.4]:
				var landed: Vector3 = await _fly(_at(PARTS[i], 0.0, 5.0), to, delay)
				if OS.get_cmdline_user_args().has("log"):
					print("       %s to %d: %s" % [PARTS[i], target, landed - _at(PARTS[i], 0.0, 5.0)])
				if landed == Vector3.INF:
					continue
				nearest_goal = minf(nearest_goal, _flat_distance(landed, goal))
				for part: int in range(furthest + 1, PARTS.size()):
					if _is_on(PARTS[part], landed):
						furthest = part
		_check(furthest <= i + 1, "from %s he gets no further than %s" % [PARTS[i], PARTS[furthest]])
		if i < PARTS.size() - 1:
			_check(nearest_goal > 15.0, "and nowhere near the goal")
	progress.selected_character = chosen
	await _close()


func _is_on(part: String, place: Vector3) -> bool:
	var on_part: Vector3 = (_level.get_node("Stage/" + part) as Node3D).to_local(place)
	return absf(on_part.y) < 3.0 and absf(on_part.x) < 12.0 and on_part.z < 0.5 and on_part.z > -float(_level.get_node("Stage/" + part).get(&"length")) - 0.5


## Where the ball comes down on the stage, or INF if it falls out.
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
		_check("red mark" in _level.intro_dialogue.pages[1], "the intro explains the marks")
	_level.intro_dialogue = null
	_level.time_attack_dialogue = null
	root.add_child(_level)
	for _i in 200:
		if _level.state == Level.State.PLAYING:
			break
		await physics_frame
	_bot = StageBot.new(_level, self)
	_bot.speed = 6.5 if time_attack else 5.0


func _close() -> void:
	(root.get_node(^"GameProgress") as PlayerProgress).is_time_attack = false
	_level.free()
	for _i in 10:
		await process_frame  # let sounds finish releasing


func _put_ball(at: Vector3) -> void:
	_level.ball.reset_to(Transform3D(Basis.IDENTITY, at))
	await _level.ball.teleported


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return ((a - b) * Vector3(1.0, 0.0, 1.0)).length()


## A place on a piece: how far to the right of its start, and how far along it.
func _at(piece: String, right: float, along: float = 0.0) -> Vector3:
	return (_level.get_node("Stage/" + piece) as Node3D).global_transform * Vector3(right, 0.0, -along)


## Where a coin is, or the given place if there are none.
func _coin(number: int, otherwise: Vector3) -> Vector3:
	var coin := _level.get_node("Coins").find_child("Coin%d" % number, true, false) as Node3D
	return coin.global_position if coin != null and not coin.is_queued_for_deletion() else otherwise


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
