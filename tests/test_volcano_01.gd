extends SceneTree
## Headless check for World 4's first stage: up the outside of a volcano, past
## fire jets and over sinking rocks. A bot clears it three times without falling
## out or getting burned: with every coin, by way of the shard, and in Time
## Attack. Also checks the ways back for a coin left behind, and that Pip can't
## fly past a whole section, let alone from the start to the goal.
## Run: godot --headless --path . --script res://tests/test_volcano_01.gd
## Add "-- coins", "-- shard", "-- time", "-- back", "-- hidden" or "-- fly" to run
## just one of them, and "log" to see where each flight lands.

const StageBot := preload("res://tests/stage_bot.gd")
const STAGE_PATH := "res://scenes/levels/volcano_01.tscn"

enum Way { COINS, SHARD, TIME_ATTACK }

## The flat floors that begin each part of the climb, in order.
const PARTS: PackedStringArray = ["StartPad", "JetTerrace", "CornerA", "CornerB", "ShoreC", "CornerD"]

var _failures: int = 0
var _level: Level
var _bot: StageBot


func _initialize() -> void:
	await StageBot.choose_character(self)
	await process_frame
	var only: PackedStringArray = OS.get_cmdline_user_args()
	var names: Array[String] = ["coins", "shard", "time"]
	var chosen: Array[String] = names.filter(func(n: String) -> bool: return only.has(n))
	var plays_all: bool = chosen.is_empty() and not only.has("back") and not only.has("fly") and not only.has("hidden")
	for way: String in names if plays_all else chosen:
		await _play(names.find(way) as Way)
	if plays_all or only.has("back"):
		await _test_way_back()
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
	if is_time_attack:
		_check(_level.get_coins_total() == 0 and not _level.has_shard(), "no coins or shard")
	else:
		var gate: SectionGate = _level.get_node("Stage/Gate")
		_check(_level.get_coins_total() == 15 and _level.has_shard(), "15 coins and a shard")
		_check(not gate.is_open and gate.section.get_child_count() == 8 and (_level.get_node("Stage/Checkpoint") as Checkpoint).is_locked, "8 coins open the gate before the checkpoint")
	await _to_the_gate()
	_note("gate")
	if not is_time_attack:
		_check((_level.get_node("Stage/Gate") as SectionGate).is_open, "the gate opens%s" % _missed_coins())
	await _over_the_basin()
	_note("furnace")
	await _through_the_furnace(way)
	await _to_the_rim()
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


func _to_the_gate() -> void:
	await _through(_at("JetA", 3.0))
	await _bot.go(_coin(1, _at("JetTerrace", 0.0, 10.0)))
	await _through(_at("JetB", -5.0))
	await _bot.go(_coin(2, _at("JetTerrace", 1.0, 16.0)))
	await _through(_at("JetC", 3.3))
	await _bot.go(_coin(3, _at("JetTerrace", 1.5, 24.0)))
	await _through(_coin(4, _at("RampB", 0.0, 12.0)))
	await _bot.go(_at("CornerA", 0.0, 5.0))
	await _past_wall_jet("JetD", 1.8, 5)
	await _past_wall_jet("JetE", -1.8, 6)
	await _past_wall_jet("JetF", 1.8, 7)
	await _through(_coin(8, _at("RampC", 0.0, 12.0)))
	await _bot.go(_at("CornerB", 0.0, 5.0))
	await _through(_at("GatePad", 0.0, 1.0))


## Waits in the safe spot before the jet, where a coin is, until there's time to get past.
func _past_wall_jet(jet: String, across: float, coin: int) -> void:
	var spot: Vector3 = _coin(coin, _at("FlameWalk", across, _along("FlameWalk", jet) - 3.4))
	await _bot.go(spot)
	await _bot.wait_at(spot, func() -> bool: return (_level.get_node("Stage/" + jet) as FireJet).get_time_to_fire() > 1.9)
	await _through(_at("FlameWalk", 0.0, _along("FlameWalk", jet) + 2.0))


func _over_the_basin() -> void:
	await _bot.go(_at("GatePad", 0.0, 8.5))
	await _hop("RockA")
	await _hop("RockB")
	if _level.get_coins_total() > 0:
		await _bot.go(_coin(9, Vector3.ZERO))
	await _bot.go(_at("IsletA", -0.6, 3.6))
	await _hop("RockC")
	await _hop("RockD")
	await _hop("RockE")
	await _bot.go(_at("ShoreB", 0.0, 2.0))
	await _through(_coin(11, _at("RampD", 0.0, 12.0)))
	await _bot.go(_at("ShoreC", 0.0, 3.0))


func _through_the_furnace(way: Way) -> void:
	await _hop("RockF")
	await _bot.go(_at("IsletB", -1.7, 1.2))
	if way == Way.SHARD:
		await _bot.go(_at("IsletB", -2.1, 2.7))
		await _hop("RockI")
		var jet: FireJet = _level.get_node("Stage/JetH")
		var spot: Vector3 = _at("ShardIslet", 2.3, 1.75)
		await _bot.wait_at(spot, func() -> bool: return jet.get_time_to_fire() > 1.9)
		await _bot.go(_at("ShardIslet", -2.0, 1.75))
		await _bot.go(_at("ShardWay", 0.0, 5.2))
		await _past_ledge_jet(_at("ShardLedge", 0.0, -0.9), _at("ShardLedge", 0.0, 4.6))
		await _bot.go((_level.get_node("StarShard") as Node3D).global_position)
		_check(_level.shard_held, "past two fires to the shard")
		await _past_ledge_jet(_at("ShardLedge", 0.0, 5.0), _at("ShardLedge", 0.0, -0.6))
		await _bot.go(_at("ShardWay", 0.0, 5.2))
		await _bot.go(_at("ShardWay", 0.0, 1.0))
		await _bot.wait_at(_at("ShardIslet", -2.0, 1.75), func() -> bool: return jet.get_time_to_fire() > 1.9)
		await _through(spot)
		await _hop("RockI")
		await _bot.go(_at("IsletB", -2.1, 2.7))
	await _bot.go(_at("IsletB", -1.7, 4.3))
	if _level.get_coins_total() > 0:
		await _bot.go(_coin(12, Vector3.ZERO))
	await _bot.go(_at("IsletB", 0.2, 4.8))
	await _hop("RockG")
	await _hop("RockH")
	await _bot.go(_coin(13, _at("CornerC", 0.0, 4.0)))


## Along the ledge behind the statue, when the jet there has just died down.
func _past_ledge_jet(from: Vector3, to: Vector3) -> void:
	await _bot.go(from)
	await _bot.wait_at(from, func() -> bool: return (_level.get_node("Stage/JetK") as FireJet).get_time_to_fire() > 2.0)
	await _bot.go(to)


func _to_the_rim() -> void:
	await _bot.go(_at("CornerC", 0.0, 5.0))
	await _through(_at("RampE", 0.0, 12.0))
	await _bot.go(_at("CornerD", 0.0, 5.0))
	await _through(_at("JetI", 3.8))
	await _bot.go(_coin(14, _at("RimWalk", 0.0, 8.5)))
	await _through(_at("JetJ", -3.8))
	await _bot.go(_coin(15, _at("RimWalk", 0.0, 15.5)))
	var goal: Vector3 = (_level.get_node("Goal") as Node3D).global_position
	await _bot.go(goal + Vector3(0.0, 0.0, 2.5))
	await _bot.go(goal)


## Every coin left behind can still be reached: the rocks lead both ways.
func _test_way_back() -> void:
	print("  -- the ways back")
	await _open(false)
	await _put_ball(_at("CornerC", 0.0, 4.0) + Vector3.UP * 0.8)
	await _bot.go(_at("CornerC", 0.0, 1.0))
	await _hop("RockH")
	await _hop("RockG")
	await _bot.go(_at("IsletB", -1.7, 4.3))
	await _bot.go(_at("IsletB", -1.7, 1.2))
	await _hop("RockF")
	await _bot.go(_at("ShoreC", 0.0, 2.5))
	_check(_bot.falls == 0 and _bot.completed == 0 and _is_near(_at("ShoreC", 0.0, 2.5)), "back through the furnace")
	await _through(_at("RampD", 0.0, 12.0))
	await _bot.go(_at("ShoreB", 0.0, 1.5))
	for rock: String in ["RockE", "RockD", "RockC"]:
		await _hop(rock)
	await _bot.go(_at("IsletA", 0.0, 2.5))
	await _hop("RockB")
	await _hop("RockA")
	await _bot.go(_at("GatePad", 0.0, 7.5))
	_check(_bot.falls == 0 and _is_near(_at("GatePad", 0.0, 7.5)), "and over the basin")
	await _close()


func _test_hidden() -> void:
	print("  -- the shard's hiding place")
	await _open(false)
	var shard: Vector3 = (_level.get_node("StarShard") as Node3D).global_position
	for piece: String in ["StartPad", "RampA", "JetTerrace", "RampB", "CornerA", "FlameWalk", "RampC", "CornerB", "GatePad", "IsletA", "ShoreB", "RampD", "ShoreC", "IsletB", "ShardIslet", "CornerC", "RampE", "CornerD", "RimWalk", "RimPad"]:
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
	for jet: Node in _level.find_children("Jet*", "Area3D", true, false):
		jet.queue_free()  # only the layout counts here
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
					if landed.y > _at(PARTS[part], 0.0, 0.0).y - 0.2:
						furthest = part
		_check(furthest <= i + 1, "from %s he gets no further than %s" % [PARTS[i], PARTS[furthest]])
		if i < PARTS.size() - 1:
			_check(nearest_goal > 15.0, "and nowhere near the goal")
	progress.selected_character = chosen
	await _close()


## Where the ball comes down on the stage, or INF if it's in the lava.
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
		_check("glow" in _level.intro_dialogue.pages[-1] and "sink" in _level.intro_dialogue.pages[-1], "the intro explains fire jets and sinking rocks")
	_level.intro_dialogue = null
	_level.time_attack_dialogue = null
	root.add_child(_level)
	for _i in 200:
		if _level.state == Level.State.PLAYING:
			break
		await physics_frame
	_bot = StageBot.new(_level, self)
	for jet: Node in _level.find_children("Jet*", "Area3D", true, false):
		(jet as FireJet).burned.connect(func(_b: Ball) -> void: print("       burned by %s" % jet.name))
	_bot.speed = 6.5 if time_attack else 5.0


func _close() -> void:
	(root.get_node(^"GameProgress") as PlayerProgress).is_time_attack = false
	_level.free()
	for _i in 10:
		await process_frame  # let sounds finish releasing


func _put_ball(at: Vector3) -> void:
	_level.ball.reset_to(Transform3D(Basis.IDENTITY, at))
	await _level.ball.teleported


func _is_near(point: Vector3) -> bool:
	return _flat_distance(_level.ball.global_position, point) < 1.5


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return ((a - b) * Vector3(1.0, 0.0, 1.0)).length()


## A place on a piece: how far to the right of its start, and how far along it.
func _at(piece: String, right: float, along: float = 0.0) -> Vector3:
	return (_level.get_node("Stage/" + piece) as Node3D).global_transform * Vector3(right, 0.0, -along)


## How far along a piece another one is.
func _along(piece: String, other: String) -> float:
	return -(_level.get_node("Stage/" + piece) as Node3D).to_local((_level.get_node("Stage/" + other) as Node3D).global_position).z


## Where a coin is, or the given place if there are none.
func _coin(number: int, otherwise: Vector3) -> Vector3:
	var coin := _level.get_node("Coins").find_child("Coin%d" % number, true, false) as Node3D
	return coin.global_position if coin != null and not coin.is_queued_for_deletion() else otherwise


## Over a rock without stopping on it.
func _hop(rock: String) -> void:
	await _bot.dash(_at(rock, 0.0), 4.0)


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
