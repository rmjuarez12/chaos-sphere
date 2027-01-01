extends SceneTree
## Headless check for World 3's first stage: up through a jungle on bouncy
## mushrooms and leaves that tip over. A bot clears it three times without
## falling: with every coin, by way of the shard behind the stone serpent, and in
## Time Attack. Also checks
## the ways back for a coin left behind, that every mushroom throws the ball
## where it should, and that Pip can't fly past a whole section, let alone from
## the start to the goal.
## Run: godot --headless --path . --script res://tests/test_jungle_01.gd
## Add "-- coins", "-- shard", "-- time", "-- back", "-- throws" or "-- fly" to run
## just some of them, and "log" to see where each flight lands.

const StageBot := preload("res://tests/stage_bot.gd")
const STAGE_PATH := "res://scenes/levels/jungle_01.tscn"

enum Way { COINS, SHARD, TIME_ATTACK }

## The flat floors that begin each part of the climb, in order.
const PARTS: PackedStringArray = ["StartPad", "TerraceB", "TerraceC", "EntryPad", "ExitPad", "PadX", "PadY"]
## Every mushroom, and the piece it throws the ball onto.
const THROWS: Dictionary[String, String] = {
	"MushroomA": "TerraceB", "MushroomB": "MushroomC", "MushroomC": "TerraceC", "MushroomD": "Stump",
	"MushroomBack": "EntryPad", "MushroomE": "LeafE", "MushroomF": "MushroomG", "MushroomG": "GoalPad", "MushroomReturn": "PadY",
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
		"back": _test_way_back, "throws": _test_throws, "fly": _test_flying,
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
		_check(_level.get_coins_total() == 15 and _level.has_shard(), "15 coins and a shard")
		_check(not gate.is_open and gate.section.get_child_count() == 7 and (_level.get_node("Stage/Checkpoint") as Checkpoint).is_locked, "7 coins open the gate before the checkpoint")
	await _up_the_mushrooms(is_time_attack)
	_note("gate")
	if not is_time_attack:
		_check((_level.get_node("Stage/Gate") as SectionGate).is_open, "the gate opens%s" % _missed_coins())
	await _over_the_leaves(way)
	_note("round the tree")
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


func _up_the_mushrooms(is_time_attack: bool) -> void:
	await _through(_at("TerraceA", 0.0, 1.5))
	if not is_time_attack:
		await _bot.go(_find_coin(1))
		await _bot.go(_at("TerraceA", 4.2, 5.0))
		await _bot.go(_find_coin(2))
		await _bot.go(_at("TerraceA", 4.2, 5.0))
		await _bot.go(_at("TerraceA", 0.0, 4.0))
	await _bounce("MushroomA")
	if not is_time_attack:
		await _bot.go(_at("TerraceB", 3.6, 5.0))
		await _bot.go(_at("TerraceB", 3.6, 16.0))
		await _bot.go(_find_coin(6))
		await _bot.go(_at("TerraceB", 3.6, 16.0))
		await _bot.go(_at("TerraceB", 3.6, 4.0))
		await _bot.settle(_at("TerraceB", 0.0, 2.5))
	await _bounce("MushroomB")
	await _land()
	if not is_time_attack:
		await _bot.go(_find_coin(7))
	await _bot.go(_at("TerraceC", 0.0, 7.5))


func _over_the_leaves(way: Way) -> void:
	await _through(_at("GatePad", 0.0, 9.5))
	if way != Way.TIME_ATTACK:
		await _to_the_tip("LeafA", _find_coin(8))
	await _through(_on_leaf("LeafA"))
	await _bot.go(_at("EntryPad", 0.0, 5.0))
	if way == Way.SHARD:
		await _fetch_shard()
	await _bot.go(_at("EntryPad", 0.0, 8.5))
	await _through(_on_leaf("LeafB"))
	if way != Way.TIME_ATTACK:
		await _to_the_tip("LeafC", _find_coin(9))
	await _through(_on_leaf("LeafC"))
	await _through(_on_leaf("LeafD"))
	await _bot.go(_at("ExitPad", 0.0, 2.5))


## Waits for the leaf to give way, onto the mushroom below.
func _fetch_shard() -> void:
	await _bot.go(_at("EntryPad", 0.0, 8.5))
	await _bot.go(_on_leaf("LeafB"))
	var mushroom: Mushroom = _level.get_node("Stage/MushroomD")
	var bounced: Array[bool] = [false]
	mushroom.bounced.connect(func(_b: Ball) -> void: bounced[0] = true, CONNECT_ONE_SHOT)
	await _bot.follow(func() -> Vector3: return mushroom.global_position, func() -> bool: return bounced[0])
	await _land()
	_check(_is_near(_at("Stump", 0.0), 4.5), "off the leaf and up to the stump")
	_check(_seen_from().is_empty(), "the shard can't be seen from the way %s" % [_seen_from()])
	var usual_speed: float = _bot.speed
	_bot.speed = 3.0
	await _bot.go(_at("Tongue", 0.0, 0.3))
	await _bot.go(_at("Tongue", 0.0, 6.5))
	_bot.speed = usual_speed
	await _bot.go(_at("MouthFloor", 0.0, 6.0))
	await _bot.go(_at("MouthFloor", 0.0, 15.5))
	await _bot.go(_at("NestFloor", 0.0))
	await _bot.go((_level.get_node("StarShard") as Node3D).global_position)
	_check(_level.shard_held, "through the serpent's mouth to the shard in its nest")
	await _bot.go(_at("NestFloor", 0.0))
	await _bot.go(_at("MouthFloor", 0.0, 15.5))
	await _bot.go(_at("MouthFloor", 0.0, 2.0))
	_bot.speed = 3.0
	await _bot.go(_at("Tongue", 0.0, 6.5))
	await _bot.go(_at("Tongue", 0.0, 0.3))
	_bot.speed = usual_speed
	await _bot.go(_at("Stump", 0.0, 0.5))
	await _bounce("MushroomBack")
	_check(_level.ball.global_position.y > _at("EntryPad", 0.0).y and _is_near(_at("EntryPad", 0.0, 5.0), 7.0), "and back to where the detour began")


## Where the camera sees the shard from, over the places that the way leads past.
func _seen_from() -> PackedStringArray:
	var shard: Vector3 = (_level.get_node("StarShard") as Node3D).global_position
	var seen: PackedStringArray = []
	for piece: String in ["StartPad", "TerraceA", "TerraceB", "TerraceC", "GatePad", "EntryPad", "ExitPad", "PadX", "PadY", "GoalPad", "Stump", "Tongue"]:
		var place: Vector3 = _at(piece, 0.0, 0.0 if piece == "Stump" else 4.0)
		for turn: int in 8:
			var eye: Vector3 = place + Vector3(0.0, 3.5, 5.0).rotated(Vector3.UP, turn * TAU / 8.0)
			var sight := PhysicsRayQueryParameters3D.create(eye, shard, StagePiece.STAGE_LAYER)
			if _level.get_world_3d().direct_space_state.intersect_ray(sight).is_empty():
				seen.append("%s %d" % [piece, turn])
	return seen


func _to_the_goal(is_time_attack: bool) -> void:
	if not is_time_attack:
		await _bot.go(_at("ExitPad", -3.2, 2.5))
		await _bot.go(_at("ExitPad", -3.2, 9.0))
		await _bot.go(_at("ExitPad", -2.0, 17.3))
		await _bot.go(_at("ExitPad", -3.2, 9.0))
		await _bot.go(_at("ExitPad", -3.2, 2.5))
		await _bot.settle(_at("ExitPad", 0.0, 2.5))
	await _bounce("MushroomE")
	await _through(_at("PadX", 0.0, 1.5))
	await _bot.go(_at("PadX", 0.0, 4.5))
	if not is_time_attack:
		await _to_the_tip("LeafF", _find_coin(13))
	await _through(_on_leaf("LeafF"))
	await _bot.go(_at("PadY", 0.0, 2.0))
	await _bounce("MushroomF")
	await _land()
	var goal: Vector3 = (_level.get_node("Goal") as Node3D).global_position
	await _bot.go(goal + Vector3(0.0, 0.0, 2.5))
	await _bot.go(goal)


## Out to the coin near the tip and straight back.
func _to_the_tip(leaf: String, coin: Vector3) -> void:
	await _bot.go(_on_leaf(leaf))
	var had: int = _level.coins_collected
	await _bot.wait_at(coin, func() -> bool: return _level.coins_collected > had)
	await _bot.go(_on_leaf(leaf))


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


## Every coin left behind can still be reached: drops and a mushroom lead back.
func _test_way_back() -> void:
	print("  -- the ways back")
	await _open(false)
	await _put_ball(_at("GoalPad", 2.0, 6.0) + Vector3.UP * 0.8)
	await _bounce("MushroomReturn")
	_check(_bot.falls == 0 and _level.ball.global_position.y > _at("PadY", 0.0).y, "from the goal")
	await _bot.go(_at("PadY", 0.0, 2.0))
	await _through(_on_leaf("LeafF"))
	await _bot.go(_at("PadX", 0.0, 3.0))
	await _through(_on_leaf("LeafE"))
	await _bot.follow(func() -> Vector3: return _at("ExitPad", 0.0, 3.0), func() -> bool: return _level.ball.global_position.y < _at("ExitPad", 0.0).y + 1.0)
	await _bot.go(_at("ExitPad", -3.2, 9.0))
	await _bot.go(_at("ExitPad", -3.2, 4.0))
	await _bot.go(_at("ExitPad", 0.0, 2.0))
	_check(_bot.falls == 0 and _is_near(_at("ExitPad", 0.0, 2.0)), "down to the giant tree")
	for leaf: String in ["LeafD", "LeafC", "LeafB"]:
		await _through(_on_leaf(leaf))
	await _bot.go(_at("EntryPad", 0.0, 5.0))
	await _bot.go(_at("EntryPad", 0.0, 1.5))
	await _through(_on_leaf("LeafA"))
	await _bot.go(_at("GatePad", 0.0, 7.0))
	_check(_bot.falls == 0 and _is_near(_at("GatePad", 0.0, 7.0)), "and back to the gate")
	await _put_ball(_at("TerraceC", 0.0, 3.0) + Vector3.UP * 0.8)
	await _bot.dash(_at("TerraceB", 3.5, 16.0), 3.0)
	await _bot.go(_at("TerraceB", 4.0, 10.0))
	await _bot.go(_at("TerraceB", 3.5, 2.0))
	await _bot.dash(_at("TerraceA", 3.5, 10.0), 3.0)
	await _bot.go(_at("TerraceA", 3.5, 5.0))
	_check(_bot.falls == 0 and _is_near(_at("TerraceA", 3.5, 5.0)), "down both terraces")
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
			ball.linear_velocity = -aside.normalized() * 6.0
			await _until(func() -> bool: return ball.linear_velocity.y > 5.0)
			await _until(func() -> bool: return ball.linear_velocity.y < 0.0)
			var target: Vector3 = mushroom.get_landing()
			await _until(func() -> bool: return ball.global_position.y < target.y + ball.ball_radius + 0.25 or ball.is_on_ground())
			worst = maxf(worst, _flat_distance(ball.global_position, target))
			is_missed = is_missed or absf(ball.global_position.y - ball.ball_radius - target.y) > 1.2
		_check(worst < 1.2 and not is_missed, "%s throws the ball onto %s (%.1f m off)" % [mushroom_name, THROWS[mushroom_name], worst])
		var place: Vector3 = _at(THROWS[mushroom_name], 0.0)
		_check(absf(place.y - mushroom.get_landing().y) < 0.15, "at its height")
	# Off the leaf and up to the shard, and the two throws that lead back.
	for mushroom_name: String in ["MushroomD", "MushroomBack", "MushroomReturn"]:
		await _test_way_back_throw(mushroom_name)
	await _close()


## Rolling into it from behind, holding the tilt in any direction until it lands:
## the floor always catches the ball.
func _test_way_back_throw(mushroom_name: String) -> void:
	var ball: Ball = _level.ball
	var mushroom: Mushroom = _level.get_node("Stage/" + mushroom_name)
	var floor_height: float = mushroom.get_landing().y
	var toward: Vector3 = -mushroom.global_basis.z
	var caught: int = 0
	for speed: float in [2.0, 7.0]:
		for i: int in 8:
			for _i in 300:
				if _level.state == Level.State.PLAYING:
					break
				await physics_frame
			_level.tilt_controller.input_enabled = false
			ball.set_gravity_direction(Vector3.DOWN)
			# One stands over the drop, so there the ball comes from above.
			var start: Vector3 = Vector3.UP * 0.4 - toward * (mushroom.radius + 1.0) if mushroom.height < 1.0 else Vector3.UP * 1.5 - toward * mushroom.radius * 0.8
			await _put_ball(mushroom.global_position + start)
			ball.linear_velocity = toward * speed
			await _until(func() -> bool: return ball.linear_velocity.y > 6.0)
			var way: Vector3 = toward.rotated(Vector3.UP, i * TAU / 8.0)
			ball.set_gravity_direction(Vector3.DOWN.rotated(Vector3.UP.cross(way), -deg_to_rad(23.0)))
			await _until(func() -> bool: return ball.linear_velocity.y < -1.0)
			await _until(func() -> bool: return ball.is_on_ground() or ball.global_position.y < floor_height)
			ball.set_gravity_direction(Vector3.DOWN)
			for _i in 90:
				await physics_frame
			caught += int(ball.global_position.y > floor_height)
	_check(caught == 16, "however it's steered, %s gets it there (%d of 16)" % [mushroom_name, caught])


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
		if i < PARTS.size() - 1:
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
		_check("mushroom" in _level.intro_dialogue.pages[-1] and "tip" in _level.intro_dialogue.pages[-1], "the intro explains mushrooms and leaves")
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


func _is_near(point: Vector3, distance: float = 1.5) -> bool:
	return _flat_distance(_level.ball.global_position, point) < distance


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return ((a - b) * Vector3(1.0, 0.0, 1.0)).length()


## A place on a piece: how far to the right of its start, and how far along it.
func _at(piece: String, right: float, along: float = 0.0) -> Vector3:
	return (_level.get_node("Stage/" + piece) as Node3D).global_transform * Vector3(right, 0.0, -along)


## Where the ball crosses a leaf, a little way from the trunk.
func _on_leaf(leaf: String) -> Vector3:
	return _at(leaf, 0.0, 3.1)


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
