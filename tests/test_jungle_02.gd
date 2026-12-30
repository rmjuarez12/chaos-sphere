extends SceneTree
## Headless check for World 4's second stage: through hollow logs, up beside a
## waterfall and past snapping plants. A bot clears it three times without
## falling or being bitten: with every coin, by way of the shard through the river
## village, and in Time Attack. Also checks that the ball can roll all the way back down, that the
## mushrooms throw it where they should, that the river doesn't keep it, and that
## Pip can't fly past a whole section.
## Run: godot --headless --path . --script res://tests/test_jungle_02.gd
## Add "-- coins", "-- shard", "-- time", "-- back", "-- throws", "-- river",
## "-- logs" or "-- fly" to run just some of them, and "log" to see where each flight lands.

const StageBot := preload("res://tests/stage_bot.gd")
const STAGE_PATH := "res://scenes/levels/jungle_02.tscn"

enum Way { COINS, SHARD, TIME_ATTACK }

## The floors that begin each part of the way, in order.
const PARTS: PackedStringArray = ["StartPad", "TerraceB", "Island", "GatePad", "LedgeA", "LedgeB", "GatePadB", "Landing", "GoalPad"]
## Every mushroom, and the piece it throws the ball onto.
const THROWS: Dictionary[String, String] = {
	"MushroomA": "LedgeA", "MushroomB": "LedgeB", "MushroomV": "Perch",
}

var _failures: int = 0
var _level: Level
var _bot: StageBot


func _initialize() -> void:
	await StageBot.choose_character(self)
	await process_frame
	var only: PackedStringArray = OS.get_cmdline_user_args()
	var tests: Dictionary[String, Callable] = {
		"coins": _play.bind(Way.COINS), "shard": _play.bind(Way.SHARD), "time": _play.bind(Way.TIME_ATTACK),
		"back": _test_way_back, "throws": _test_throws, "river": _test_river, "logs": _test_logs, "fly": _test_flying,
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
		_check(_level.get_coins_total() == 18 and _level.has_shard(), "18 coins and a shard")
		_check(not gate.is_open and gate.section.get_child_count() == 7 and (_level.get_node("Stage/Checkpoint") as Checkpoint).is_locked, "7 coins open the gate before the checkpoint")
		var second: SectionGate = _level.get_node("Stage/GateB")
		_check(not second.is_open and second.section.get_child_count() == 9 and (_level.get_node("Stage/CheckpointB") as Checkpoint).is_locked, "9 more open the one after the garden")
	await _over_the_river(is_time_attack)
	_note("gate")
	if not is_time_attack:
		_check((_level.get_node("Stage/Gate") as SectionGate).is_open, "the gate opens%s" % _missed_coins())
	await _up_the_waterfall(way)
	_note("garden")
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


func _over_the_river(is_time_attack: bool) -> void:
	if not is_time_attack:
		await _bot.go(_find_coin(1))
		await _bot.go(_at("TerraceA", -3.6, 10.5))
		await _bot.go(_find_coin(3))
		await _bot.go(_at("TerraceA", 3.6, 10.5))
		await _bot.go(_find_coin(2))
	else:
		await _bot.go(_at("TerraceA", 3.6, 5.0))
	await _bot.go(_at("TerraceA", 3.6, 11.0))
	await _bot.go(_at("TerraceA", 0.0, 14.0))
	if not is_time_attack:
		await _bot.go(_find_coin(4))
	await _bot.go(_at("TerraceB", 0.0, 7.0))
	await _bot.go(_at("LogA", 0.0, 1.0))
	if not is_time_attack:
		await _bot.dash(_find_coin(5), 3.0)
	await _bot.go(_at("LogA", 0.0, 22.0))
	await _bot.go(_at("Island", 0.0) if is_time_attack else _find_coin(6))
	await _bot.go(_at("LogB", 0.0, -1.5))
	await _bot.go(_at("LogB", 0.0, 2.0))
	if not is_time_attack:
		await _bot.dash(_find_coin(7), 3.0)
	await _bot.go(_at("LogB", 0.0, 34.0))
	await _bot.go(_at("Rest", 0.0))
	await _bot.go(_at("GatePad", 0.0, 1.0))


func _up_the_waterfall(way: Way) -> void:
	await _bot.go(_at("GatePad", 0.0, 8.5))
	if way != Way.TIME_ATTACK:
		await _bot.go(_find_coin(8))
		await _bot.go(_at("Foot", -2.8, 3.0))
	await _bot.go(_at("Foot", 0.0, 3.0))
	if way == Way.SHARD:
		await _fetch_shard()
	await _bounce("MushroomA")
	if way != Way.TIME_ATTACK:
		await _bot.go(_find_coin(9))
	await _bot.go(_at("LedgeA", 0.0, 6.0))
	await _bounce("MushroomB")
	if way != Way.TIME_ATTACK:
		await _bot.go(_find_coin(11))


## Over the bridge, through the village and up to the back of the waterfall. Then
## all the way back.
func _fetch_shard() -> void:
	_check(_seen_from().is_empty(), "the shard can't be seen from the way %s" % [_seen_from()])
	var usual_speed: float = _bot.speed
	await _bot.go(_at("Foot", 3.4, 5.5))
	_bot.speed = 3.5
	await _bot.go(_at("VillageBridge", 0.0, 0.5))
	await _bot.go(_at("VillageBridge", 0.0, 16.5))
	_bot.speed = usual_speed
	await _bot.go(_at("DeckA", 0.0, 4.4))
	await _past_plant("PlantV", _at("SnapWalk", 0.0, 1.0), _at("SnapWalk", 0.0, 11.0))
	await _bot.go(_at("DeckB", -1.5, 3.9))
	await _bounce("MushroomV")
	_check(_level.ball.global_position.y > _at("Perch", 0.0).y, "up to the back of the waterfall")
	await _bot.go(_at("Behind", 0.0, 12.0))
	await _bot.go((_level.get_node("StarShard") as Node3D).global_position)
	_check(_level.shard_held, "to the shard behind it")
	await _bot.go(_at("Behind", 0.0, 12.0))
	await _bot.go(_at("Perch", 0.0, 3.0))
	await _bot.dash(_at("Perch", 0.0, -1.2), 3.0)
	await _land()
	_check(_is_near(_at("DeckB", 0.0, 4.0), 5.5), "back down into the village")
	await _bot.go(_at("DeckB", 0.0, 1.2))
	await _past_plant("PlantV", _at("SnapWalk", 0.0, 11.0), _at("SnapWalk", 0.0, 1.0))
	await _bot.go(_at("DeckA", 0.0, 4.4))
	_bot.speed = 3.5
	await _bot.go(_at("VillageBridge", 0.0, 16.5))
	await _bot.go(_at("VillageBridge", 0.0, 0.5))
	_bot.speed = usual_speed
	await _bot.go(_at("Foot", 3.4, 5.5))
	await _bot.go(_at("Foot", 0.0, 3.0))


## Where the camera sees the shard from, over the places that the way leads past.
func _seen_from() -> PackedStringArray:
	var shard: Vector3 = (_level.get_node("StarShard") as Node3D).global_position
	var falls: Waterfall = _level.get_node("Stage/Waterfall")
	var seen: PackedStringArray = []
	for piece: String in ["StartPad", "TerraceB", "Island", "Rest", "GatePad", "Foot", "LedgeA", "LedgeB", "PathA", "VillageBridge", "DeckA"]:
		for along: float in [0.0, 4.0, 9.0, 14.0]:
			for turn: int in 8:
				var eye: Vector3 = _at(piece, 0.0, along) + Vector3(0.0, 3.5, 5.0).rotated(Vector3.UP, turn * TAU / 8.0)
				var sight := PhysicsRayQueryParameters3D.create(eye, shard, StagePiece.STAGE_LAYER)
				if not _level.get_world_3d().direct_space_state.intersect_ray(sight).is_empty():
					continue
				# Nobody sees through the water, but the ball rolls through it.
				var from: Vector3 = falls.to_local(eye)
				var to: Vector3 = falls.to_local(shard)
				var at: Vector3 = from.lerp(to, inverse_lerp(from.z, to.z, falls.reach)) if from.z > falls.reach else Vector3.INF
				if at == Vector3.INF or absf(at.x) > falls.width * 0.5 or at.y > 0.0:
					seen.append("%s %.0f/%d" % [piece, along, turn])
	return seen


func _to_the_goal(is_time_attack: bool) -> void:
	await _bot.go(_at("LedgeB", 0.0, 13.0))
	await _past_plant("PlantB", _at("PathA", 0.0, 2.2), _at("PathA", 0.0, 10.0))
	await _past_plant("PlantC", _at("PathA", 0.0, 10.0), _at("CornerA", 0.0, 2.0))
	if not is_time_attack:
		await _bot.go(_find_coin(13))
	await _past_plant("PlantD", _at("PathB", 0.0, 1.5), _at("PathB", 0.0, 10.0))
	await _past_plant("PlantE", _at("PathB", 0.0, 10.0), _at("CornerB", 0.0, 2.0))
	if not is_time_attack:
		await _bot.go(_find_coin(15))
	await _past_plant("PlantF", _at("PathC", 0.0, 1.0), _at("PathC", 0.0, 8.2))
	await _past_plant("PlantG", _at("PathC", 0.0, 8.2), _at("PathC", 0.0, 15.0))
	if not is_time_attack:
		_check((_level.get_node("Stage/GateB") as SectionGate).is_open, "the second gate opens%s" % _missed_coins())
	await _bot.go(_at("GatePadB", 0.0, 10.5))
	await _bot.go(_at("LogC", 0.0, 1.0))
	if not is_time_attack:
		await _bot.dash(_find_coin(17), 3.0)
		await _bot.dash(_find_coin(18), 3.0)
	await _past_plant("PlantH", _at("LogC", 0.0, 26.5), _at("Landing", 0.0, 7.5))
	await _bot.go(_at("Landing", 0.0, 13.0))
	await _bot.go(_at("GoalPad", 0.0, 2.0))
	var goal: Vector3 = (_level.get_node("Goal") as Node3D).global_position
	await _bot.go(goal + Vector3(0.0, 0.0, 2.5))
	await _bot.go(goal)


## Waits in front of the plant until there's time to get past.
func _past_plant(plant_name: String, before: Vector3, behind: Vector3) -> void:
	var plant: SnappingPlant = _level.get_node("Stage/" + plant_name)
	await _bot.wait_at(before, func() -> bool:
		return _is_near(before, 1.0) and plant.phase == SnappingPlant.Phase.OPEN and plant.get_time_to_snap() > 2.5)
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


## Whoever turns around for a coin or the shard can roll all the way back down.
func _test_way_back() -> void:
	print("  -- the ways back")
	await _open(true)
	await _put_ball(_at("Landing", 5.0, 10.0) + Vector3.UP * 0.8)
	await _bot.go(_at("Landing", 4.5, 2.0))
	var plant: SnappingPlant = _level.get_node("Stage/PlantH")
	await _bot.wait_at(_at("Landing", 4.5, 2.0), func() -> bool: return plant.phase == SnappingPlant.Phase.OPEN and plant.get_time_to_snap() > 2.5)
	await _bot.go(_at("Landing", 0.0, 1.0))
	await _bot.go(_at("LogC", 0.0, 20.0))
	await _bot.go(_at("GatePadB", 0.0, 8.0))
	_check(_bot.falls == 0 and _is_near(_at("GatePadB", 0.0, 8.0)), "down the last log")
	await _put_ball(_at("LedgeB", 2.0, 8.0) + Vector3.UP * 0.8)
	await _bot.go(_at("LedgeB", 3.0, 1.5))
	await _bot.dash(_at("LedgeA", 3.0, 15.0), 3.0)
	await _bot.go(_at("LedgeA", 3.0, 12.0))
	await _bot.go(_at("LedgeA", 3.0, 2.0))
	await _bot.dash(_at("Foot", 3.0, 11.0), 3.0)
	await _bot.go(_at("Foot", 3.0, 8.0))
	await _bot.go(_at("GatePad", 0.0, 5.0))
	_check(_bot.falls == 0 and _is_near(_at("GatePad", 0.0, 5.0)), "down beside the waterfall")
	await _bot.go(_at("Rest", 0.0))
	for spot: Vector3 in [_at("LogB", 0.0, 36.5), _at("LogB", 0.0, 32.0), _at("LogB", 0.0, 1.0), _at("Island", 0.0), _at("LogA", 0.0, 24.5), _at("LogA", 0.0, 20.0), _at("LogA", 0.0, 1.0), _at("TerraceB", 2.0, 7.0)]:
		await _bot.go(spot)
	_check(_bot.falls == 0 and _is_near(_at("TerraceB", 2.0, 7.0)), "and through both logs")
	await _close()


## No log cuts into another, a rail or a tree: it only rests on the floors at its ends.
func _test_logs() -> void:
	print("  -- the logs")
	await _open(true)
	for _i in 3:
		await physics_frame
	for trunk: Node in _level.get_node("Stage").get_children().filter(func(n: Node) -> bool: return n is HollowLog):
		var touched: Dictionary[String, bool] = {}
		for shape: Node in trunk.get_children():
			if shape is not CollisionShape3D:
				continue
			var query := PhysicsShapeQueryParameters3D.new()
			query.shape = (shape as CollisionShape3D).shape
			query.transform = (shape as CollisionShape3D).global_transform
			query.collision_mask = StagePiece.STAGE_LAYER
			query.exclude = [(trunk as HollowLog).get_rid()]
			for hit: Dictionary in _level.get_world_3d().direct_space_state.intersect_shape(query):
				if hit["collider"] is not NarrowBridge and hit["collider"] is not RoundFloor:
					touched[(hit["collider"] as Node).name] = true
		_check(touched.is_empty(), "%s touches nothing but floors %s" % [trunk.name, touched.keys()])
	await _close()


## The river is only to look at: falling in is like falling off the stage.
func _test_river() -> void:
	print("  -- into the river")
	await _open(true)
	var falls: int = 0
	for river_name: String in ["LowerRiver", "UpperRiverA", "UpperRiverB", "UpperRiverC"]:
		var river: River = _level.get_node("Stage/" + river_name)
		await _put_ball(river.global_transform * (BendLine.get_pose(river.length, river.turn_degrees, river.length * 0.5) * Vector3(2.0, 3.0, 0.0)))
		await _until(func() -> bool: return _bot.falls > falls)
		_check(_bot.falls == falls + 1, "out of %s" % river_name)
		falls = _bot.falls
		await _until(func() -> bool: return _level.state == Level.State.PLAYING)
	await _close()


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
			await _until(func() -> bool: return ball.global_position.y < target.y + ball.ball_radius + 0.25 or ball.is_on_ground())
			worst = maxf(worst, _flat_distance(ball.global_position, target))
			is_missed = is_missed or absf(ball.global_position.y - ball.ball_radius - target.y) > 1.2
		_check(worst < 1.2 and not is_missed, "%s throws the ball onto %s (%.1f m off)" % [mushroom_name, THROWS[mushroom_name], worst])
		var place: Vector3 = _at(THROWS[mushroom_name], 0.0)
		_check(absf(place.y - mushroom.get_landing().y) < 0.15, "at its height")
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
			var to: Vector3 = goal if target == PARTS.size() else _at(PARTS[target], 0.0, 5.0)
			for delay: float in [0.0, 0.4]:
				var landed: Vector3 = await _fly(_at(PARTS[i], 0.0, 5.0), to, delay)
				if OS.get_cmdline_user_args().has("log"):
					print("       %s to %d: %s" % [PARTS[i], target, landed - _at(PARTS[i], 0.0, 5.0)])
				if landed == Vector3.INF:
					continue
				nearest_goal = minf(nearest_goal, _flat_distance(landed, goal))
				for part: int in range(furthest + 1, PARTS.size()):
					if landed.y > _at(PARTS[part], 0.0, 0.0).y - 0.2 and _flat_distance(landed, _at(PARTS[part], 0.0, 5.0)) < 12.0:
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
		_check("open" in _level.intro_dialogue.pages[0] and "tremble" in _level.intro_dialogue.pages[0], "the intro explains the plants")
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
