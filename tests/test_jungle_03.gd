extends SceneTree
## Headless check for World 4's third stage: up and around a giant tree, past
## swinging logs and snapping plants, over leaves and a chain of mushrooms. A bot
## clears it three times without falling or being bitten: with every coin, by way
## of the shard, and in Time Attack. Also checks that a coin left behind can
## still be reached, that the mushrooms throw the ball where they should, that
## nothing cuts into anything else, and that Pip can't fly past a whole section.
## Run: godot --headless --path . --script res://tests/test_jungle_03.gd
## Add "-- coins", "-- shard", "-- time", "-- back", "-- throws", "-- clash" or
## "-- fly" to run just some of them, and "log" to see where each flight lands.

const StageBot := preload("res://tests/stage_bot.gd")
const STAGE_PATH := "res://scenes/levels/jungle_03.tscn"

enum Way { COINS, SHARD, TIME_ATTACK }

## Where each part of the way begins: how far around the tree (0 = north, going
## east), and how high. The first ones are on the way to it.
const PARTS: Array[Vector2] = [Vector2(-1.0, 0.0), Vector2(180.0, 7.0), Vector2(299.5, 7.0), Vector2(364.5, 14.0),
	Vector2(72.0, 21.0), Vector2(207.5, 21.0), Vector2(316.5, 33.5), Vector2(97.0, 33.5)]
## Every mushroom, and how high the floor is that it throws the ball onto.
const THROWS: Dictionary[String, float] = {
	"MushroomA": 7.0, "MushroomB": 14.0, "MushroomC": 21.0, "MushroomShard": 27.0,
	"MushroomD": 27.4, "MushroomE": 33.5, "MushroomF": 40.3,
}
const TREE := Vector3(0.0, 0.0, -51.0)

var _failures: int = 0
var _level: Level
var _bot: StageBot


func _initialize() -> void:
	await StageBot.choose_character(self)
	await process_frame
	var only: PackedStringArray = OS.get_cmdline_user_args()
	var tests: Dictionary[String, Callable] = {
		"coins": _play.bind(Way.COINS), "shard": _play.bind(Way.SHARD), "time": _play.bind(Way.TIME_ATTACK),
		"back": _test_way_back, "throws": _test_throws, "clash": _test_clashes, "fly": _test_flying,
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
		_check(_level.get_coins_total() == 19 and _level.has_shard(), "19 coins and a shard")
		_check(not gate.is_open and gate.section.get_child_count() == 6 and (_level.get_node("Stage/Checkpoint") as Checkpoint).is_locked, "6 coins open the gate before the checkpoint")
		var second: SectionGate = _level.get_node("Stage/GateB")
		_check(not second.is_open and second.section.get_child_count() == 7 and (_level.get_node("Stage/CheckpointB") as Checkpoint).is_locked, "7 more open the second one")
	await _to_the_tree(is_time_attack)
	_note("gate")
	if not is_time_attack:
		_check((_level.get_node("Stage/Gate") as SectionGate).is_open, "the gate opens%s" % _missed_coins())
	await _to_the_second_ring(way)
	_note("second ring")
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


func _to_the_tree(is_time_attack: bool) -> void:
	if not is_time_attack:
		await _bot.go(_find_coin(1))
	await _past_log("LogA")
	if not is_time_attack:
		await _bot.go(_find_coin(2))
		await _bot.go(_find_coin(3))
		await _bot.go(_at("Foot", -3.0, 3.0))
	await _bot.go(_at("Foot", 0.0, 2.5))
	await _bounce("MushroomA")
	await _around(180.0, 198.0, 7.0)
	if not is_time_attack:
		await _bot.go(_find_coin(5))
	await _past_log("LogB")
	if not is_time_attack:
		await _bot.go(_find_coin(6))
	await _past_log("LogC")
	await _bot.go(_ring(267.0, 7.0))


func _to_the_second_ring(way: Way) -> void:
	await _around(267.0, 280.0, 7.0)
	if way != Way.TIME_ATTACK:
		await _bot.go(_ring(292.0, 7.0, 11.0))
		await _bot.dash(_find_coin(7), 3.0)
		await _bot.go(_ring(299.0, 7.0, 9.0))
	await _bot.go(_ring(303.0, 7.0, 11.0))
	await _bounce("MushroomB")
	if way != Way.TIME_ATTACK:
		await _bot.go(_find_coin(9))
		await _bot.go(_ring(368.0, 14.0, 11.0))
	await _bounce("MushroomC")
	await _bot.go(_ring(72.0, 21.0))
	if way != Way.SHARD:
		return
	await _fetch_shard()


## Through the hollow log, around the other giant tree, past the log behind it, and up
## to the treehouse that nobody sees from the way. Then all the way back.
func _fetch_shard() -> void:
	var seen: PackedStringArray = _seen_from()
	_check(seen.is_empty(), "the shard can't be seen from the way %s" % [seen])
	await _bot.go(_ring(84.5, 21.0, 13.5))
	await _bot.go(_at("ShardLog", 0.0, 7.0))
	await _bot.go(_at("ShardLog", 0.0, 15.8))
	for turn: float in [-55.0, -20.0, 20.0, 55.0]:
		await _bot.go(_around_shard_tree(turn))
	await _bot.go(_at("ShardWalk", 0.0, -0.6))
	await _past_log("LogH")
	await _bot.go(_at("ShardPad", 0.0, 0.0))
	await _bounce("MushroomShard")
	await _bot.go((_level.get_node("StarShard") as Node3D).global_position)
	_check(_level.shard_held, "up to the shard behind the hidden treehouse")
	var back: Vector3 = (_at("ShardPad", 0.0, 0.0) - _at("ShardTop", 0.0, 0.0)) * Vector3(1.0, 0.0, 1.0)
	await _bot.go(_at("ShardTop", 0.0, 0.0) + back.normalized() * 2.0)
	await _bot.dash(_at("ShardTop", 0.0, 0.0) + back.normalized() * 6.0, 3.0)
	await _land()
	_check(_is_near(_at("ShardPad", 0.0, 0.0), 5.2), "and down again")
	await _bot.go(_at("ShardWalk", 0.0, 8.6))
	await _past_log("LogH", -1.0)
	for turn: float in [55.0, 20.0, -20.0, -55.0]:
		await _bot.go(_around_shard_tree(turn))
	await _bot.go(_at("ShardLog", 0.0, 15.8))
	await _bot.go(_at("ShardLog", 0.0, 13.0))
	await _bot.go(_at("ShardLog", 0.0, 1.0))
	await _bot.go(_ring(84.5, 21.0))


## On the deck around the tree behind the hollow log: 0 = halfway, 90 = where the walk
## behind it starts.
func _around_shard_tree(turn: float) -> Vector3:
	var middle: Vector3 = _at("ShardDeck", 0.0, 0.0)
	var along: Vector3 = (_at("ShardWalk", 0.0, 8.0) - _at("ShardWalk", 0.0, 0.0)).normalized()
	return middle + along.rotated(Vector3.UP, deg_to_rad(90.0 - turn)) * 5.9


## Where the camera sees the shard from, all along the way to the goal.
func _seen_from() -> PackedStringArray:
	var shard: Vector3 = (_level.get_node("StarShard") as Node3D).global_position
	var places: Dictionary[String, Vector3] = {}
	for z: float in [3.0, -4.0, -12.0, -20.0, -27.0, -32.0]:
		places["start %.0f" % z] = Vector3(0.0, 0.0, z)
	for ring: Vector3 in [Vector3(168.0, 312.0, 7.0), Vector3(355.0, 400.0, 14.0), Vector3(61.0, 215.0, 21.0), Vector3(334.0, 480.0, 33.5)]:
		for bearing: float in range(int(ring.x), int(ring.y), 9):
			places["%.0f/%.0f" % [ring.z, bearing]] = _ring(bearing, ring.z)
	var seen: PackedStringArray = []
	for place: String in places:
		for turn: int in 8:
			var eye: Vector3 = places[place] + Vector3(0.0, 3.5, 5.0).rotated(Vector3.UP, turn * TAU / 8.0)
			var sight := PhysicsRayQueryParameters3D.create(eye, shard, StagePiece.STAGE_LAYER)
			if _level.get_world_3d().direct_space_state.intersect_ray(sight).is_empty():
				seen.append("%s/%d" % [place, turn])
	return seen


func _to_the_goal(is_time_attack: bool) -> void:
	await _past_plant("PlantA", _ring(84.0, 21.0), _ring(112.0, 21.0))
	await _past_log("LogD")
	if not is_time_attack:
		await _bot.go(_find_coin(12))
	await _past_plant("PlantB", _ring(145.5, 21.0), _ring(172.5, 21.0))
	if not is_time_attack:
		await _bot.go(_find_coin(13))
		_check((_level.get_node("Stage/GateB") as SectionGate).is_open, "the second gate opens%s" % _missed_coins())
	await _around(173.0, 189.0, 21.0)
	await _bot.go(_ring(200.0, 21.0, 11.0))
	await _bot.go(_ring(207.5, 21.0, 10.0) if is_time_attack else _find_coin(14))
	await _bot.go(_ring(211.0, 21.0, 11.0))
	await _bounce("MushroomD")  # which throws it onto the next one
	await _until(func() -> bool: return _level.ball.linear_velocity.y > 5.0)
	await _land()
	await _bot.go(_ring(319.0, 33.5, 11.0))
	await _bot.go(_ring(335.0, 33.5))
	await _past_log("LogE")
	if not is_time_attack:
		await _bot.go(_find_coin(17))
	await _past_log("LogF")
	await _bot.go(_ring(392.0, 33.5))
	await _past_plant("PlantC", _ring(393.0, 33.5), _ring(420.0, 33.5))
	await _past_log("LogG")
	await _bot.go(_ring(451.0, 33.5))
	await _bounce("MushroomF")
	var goal: Node3D = _level.get_node("Goal")
	await _bot.go(goal.global_position + goal.global_basis.z * 2.5)
	await _bot.go(goal.global_position)


func _part(place: Vector2) -> Vector3:
	return Vector3(0.0, place.y, 1.0) if place.x < 0.0 else _ring(place.x, place.y)


## A place on a ring around the tree.
func _ring(bearing: float, height: float, radius: float = 13.0) -> Vector3:
	var turn: float = deg_to_rad(bearing)
	return TREE + Vector3(sin(turn) * radius, height, -cos(turn) * radius)


func _around(from: float, to: float, height: float) -> void:
	for step: int in ceili((to - from) / 14.0):
		await _bot.go(_ring(minf(from + (step + 1) * 14.0, to), height))


## Waits in front of the log until it's out of the way on one side for long
## enough, and goes past it there.
## `way` = -1: from the other end.
func _past_log(log_name: String, way: float = 1.0) -> void:
	var swinging: SwingingLog = _level.get_node("Stage/" + log_name)
	# Along the ring if it's on one, and rather on the inside of the bend.
	var place: Callable = func(along: float, aside: float) -> Vector3:
		if swinging.global_position.y < 1.0 or log_name == "LogH":
			return swinging.global_transform * Vector3(aside, 0.0, -along * way)
		var from: Vector3 = swinging.global_position - TREE
		return _ring(rad_to_deg(atan2(from.x, -from.z) + along / 13.0), from.y, 13.0 - aside)
	var before: Vector3 = place.call(-3.2, 0.4)
	await _bot.wait_at(before, func() -> bool:
		if not _is_near(before, 0.6):
			return false
		for i: int in 15:
			if swinging.get_offset(0.2 + i * 0.1) > -0.7:
				return false
		return true)
	var normal_speed: float = _bot.speed
	await _bot.dash(place.call(0.0, 1.2), 6.5)
	await _bot.dash(place.call(2.0, 1.0), 6.0)
	_bot.speed = normal_speed
	await _bot.go(place.call(3.6, 0.4))


## Waits in front of the plant until there's time to get past.
func _past_plant(plant_name: String, before: Vector3, behind: Vector3) -> void:
	var plant: SnappingPlant = _level.get_node("Stage/" + plant_name)
	await _bot.wait_at(before, func() -> bool:
		return _is_near(before, 0.8) and _level.ball.linear_velocity.length() < 1.5 and plant.phase == SnappingPlant.Phase.OPEN and plant.get_time_to_snap() > 2.5)
	await _bot.dash(plant.global_position, 6.5)
	await _bot.dash(before.lerp(behind, 0.5) + (behind - before) * 0.4, 6.0)
	await _bot.go(behind)


## Rolls into a mushroom, and lets it throw the ball without steering.
func _bounce(mushroom_name: String) -> void:
	var mushroom: Mushroom = _level.get_node("Stage/" + mushroom_name)
	var bounced: Array[bool] = [false]
	mushroom.bounced.connect(func(_b: Ball) -> void: bounced[0] = true, CONNECT_ONE_SHOT)
	await _bot.wait_at(mushroom.global_position, func() -> bool: return bounced[0])
	await _land()


func _land() -> void:
	_bot.release()
	for _i in 15:
		await physics_frame
	for _i in 300:
		if _level.ball.is_on_ground() and _level.ball.linear_velocity.y < 3.0:
			return
		await physics_frame


## Down again from one part to the one before, for a coin left behind there.
func _test_way_back() -> void:
	print("  -- the ways back")
	await _open(true)
	await _put_ball(_ring(173.0, 21.0) + Vector3.UP * 0.8)
	await _bot.go(_ring(173.0, 21.0))
	await _past_plant("PlantB", _ring(173.0, 21.0), _ring(145.5, 21.0))
	_check(_bot.falls == 0 and _is_near(_ring(145.5, 21.0)), "back past the plant")
	await _put_ball(_ring(57.0, 21.0, 12.0) + Vector3.UP * 0.8)
	await _put_ball(_ring(303.0, 7.0, 10.0) + Vector3.UP * 0.8)
	await _bot.go(_ring(292.0, 7.0, 11.0))
	await _bot.go(_ring(278.0, 7.0))
	_check(_bot.falls == 0 and _is_near(_ring(278.0, 7.0)), "back over the first leaf")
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
		if piece is not JungleTree and piece is not JungleBranch and piece is not HollowLog and piece is not DroopingLeaf and piece is not Mushroom:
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
	if piece is JungleTree and (other is TrunkWindow or other is TreeHouse):
		return _flat_distance((piece as Node3D).global_position, (other as Node3D).global_position) < 6.0
	if piece is JungleTree:
		return other is JungleTree or other is JungleBranch or other is DroopingLeaf or other is RoundFloor
	if piece is JungleBranch:
		return other is JungleTree or other is Mushroom or other is NarrowBridge
	if piece is Mushroom:
		return other is JungleBranch or other is NarrowBridge or other is RoundFloor
	if piece is HollowLog:
		return other is NarrowBridge or other is RoundFloor
	return other is JungleTree


## From wherever the ball touches it, and however fast.
func _test_throws() -> void:
	print("  -- the throws")
	await _open(true)
	var ball: Ball = _level.ball
	for mushroom_name: String in THROWS:
		var mushroom: Mushroom = _level.get_node("Stage/" + mushroom_name)
		var worst: float = 0.0
		var is_missed: bool = false
		for i: int in 5:
			var aside: Vector3 = Vector3(sin(i * TAU / 5.0), 0.0, cos(i * TAU / 5.0)) * mushroom.radius * 0.6
			_level.tilt_controller.input_enabled = false
			ball.reset_to(Transform3D(Basis.IDENTITY, mushroom.global_position + aside + Vector3.UP * (ball.ball_radius + 1.0)))
			await ball.teleported
			ball.set_gravity_direction(Vector3.DOWN)
			ball.linear_velocity = -aside.normalized() * minf(6.0, mushroom.radius * 4.0)
			await _until(func() -> bool: return ball.linear_velocity.y > 5.0)
			await _until(func() -> bool: return ball.linear_velocity.y < 0.0)
			var target: Vector3 = mushroom.get_landing()
			await _until(func() -> bool: return ball.global_position.y < target.y + ball.ball_radius + 0.35 or ball.is_on_ground())
			worst = maxf(worst, _flat_distance(ball.global_position, target))
			is_missed = is_missed or absf(ball.global_position.y - ball.ball_radius - target.y) > 1.2
		_check(worst < 1.3 and not is_missed, "%s throws the ball to the same spot (%.1f m off)" % [mushroom_name, worst])
		_check(absf(THROWS[mushroom_name] - mushroom.get_landing().y) < 0.15, "at the right height")
	await _close()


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
			var to: Vector3 = goal if target == PARTS.size() else _part(PARTS[target])
			for delay: float in [0.0, 0.4]:
				var landed: Vector3 = await _fly(_part(PARTS[i]), to, delay)
				if OS.get_cmdline_user_args().has("log"):
					print("       %s to %d: %s" % [PARTS[i], target, landed - _part(PARTS[i])])
				if landed == Vector3.INF:
					continue
				if landed.y > goal.y - 1.5:  # the tree's top is right above everything else
					nearest_goal = minf(nearest_goal, _flat_distance(landed, goal))
				for part: int in range(furthest + 1, PARTS.size()):
					if landed.y > _part(PARTS[part]).y - 0.2 and _flat_distance(landed, _part(PARTS[part])) < 12.0:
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
		_check("logs" in _level.intro_dialogue.pages[0] and "left" in _level.intro_dialogue.pages[0], "the intro explains the logs")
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


func _close() -> void:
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
