extends SceneTree
## Headless check for World 4's second stage: through lava tubes, and up between
## them on geysers. A bot clears it three times without falling into the lava or
## getting burned: with every coin, by way of the shard, and in Time Attack.
## Also checks the ways back for a coin left behind, and that Pip can't fly out
## of a cave, not even with a geyser's help.
## Run: godot --headless --path . --script res://tests/test_volcano_02.gd
## Add "-- coins", "-- shard", "-- time", "-- back", "-- hidden" or "-- fly" to run
## just one of them.

const StageBot := preload("res://tests/stage_bot.gd")
const STAGE_PATH := "res://scenes/levels/volcano_02.tscn"

enum Way { COINS, SHARD, TIME_ATTACK }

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
	await _through_the_first_cave()
	_note("river")
	await _through_the_second_cave(way)
	_note("gate")
	if not is_time_attack:
		_check((_level.get_node("Stage/Gate") as SectionGate).is_open, "the gate opens%s" % _missed_coins())
	await _to_the_summit()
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


func _through_the_first_cave() -> void:
	await _through(_at("TubeAFloor", 2.8, 8.0))
	await _bot.go(_coin(1, _at("TubeAFloor", 0.0, 11.2)))
	await _through(_at("TubeAFloor", -2.8, 15.0))
	await _bot.go(_coin(2, _at("TubeAFloor", 0.0, 18.2)))
	await _through(_at("TubeAFloor", 2.8, 22.0))
	await _bot.go(_coin(3, _at("CaveAFloor", 0.0, 3.0)))
	await _ride_geyser("GeyserA", "LedgeA")
	await _bot.go(_coin(4, _at("LedgeA", 0.0, 7.5)))
	await _bot.go(_at("LedgeA", 4.0, 7.5))


func _through_the_second_cave(way: Way) -> void:
	await _bot.go(_at("RiverMouth", 0.0, 1.0))
	await _bot.go(_coin(5, _at("TubeB", -1.7, 6.0)))
	await _bot.go(_at("TubeB", -1.0, 9.4))
	await _bot.go(_coin(6, _at("TubeB", 1.7, 9.8)))
	await _past_wall_jet("TubeB", "JetD", _at("TubeB", 1.7, 10.4))
	await _bot.go(_at("TubeB", 1.2, 18.4))
	await _bot.go(_at("TubeB", -1.7, 19.0))
	await _through(_coin(7, _at("TubeB", -1.7, 24.0)))
	await _bot.go(_at("ShoreA", -2.5, 3.4))
	if way == Way.SHARD:
		await _fetch_the_shard()
	await _to_the_island()
	await _bot.go(_coin(8, _at("Island", 0.0, 1.5)))
	await _ride_geyser("GeyserB", "LedgeB")
	await _bot.go(_at("LedgeB", -3.0, 9.7))
	await _through(_at("TubeC", 0.0, 2.0))


## Off the way to a geyser that throws back up to a closed shaft of the mine: over
## planks past a jet, then up a second geyser. The way back is the same, down to
## the shore.
func _fetch_the_shard() -> void:
	await _hop("RockA")
	await _bot.go(_at("RockB", 0.0))  # slower: the way turns here
	await _hop("RockD")
	await _bot.go(_at("ShardIslet", -1.0, 3.0))
	await _ride_geyser("GeyserS", "ShardLedge")
	await _bot.go(_at("ShaftFloor", -1.3, -1.6))
	await _bot.go(_at("ShaftFloor", -1.0, 1.4))
	await _past_plank_jet(_at("ShaftPlanks", 0.0, -0.6), _at("RoomFloor", 0.0, 1.0))
	await _ride_geyser("GeyserR", "ShardFloor")
	await _bot.go((_level.get_node("StarShard") as Node3D).global_position)
	_check(_level.shard_held, "the shard is at the end of the shaft")
	await _through(_at("ShardFloor", -3.4, 1.5))
	await _bot.wait_at(_at("RoomFloorB", 0.0, 6.0), func() -> bool:
		return _level.ball.is_on_ground() and _level.ball.global_position.y < _at("RoomFloorB", 0.0).y + 1.0)
	await _bot.go(_at("RoomFloor", 0.0, 2.0))
	await _past_plank_jet(_at("RoomFloor", 0.0, 0.6), _at("ShaftPlanks", 0.0, -2.0))
	await _bot.go(_at("ShaftFloor", -1.0, 1.4))
	await _bot.go(_at("ShaftFloor", -1.3, -1.6))
	await _through(_at("ShaftFloor", 4.6, -1.4))
	await _bot.wait_at(_at("ShoreA", -5.0, 1.8), func() -> bool:
		return _level.ball.is_on_ground() and _level.ball.global_position.y < _at("ShoreA", 0.0).y + 1.0)
	_check(_level.shard_held and _bot.falls == 0, "and the way on is back down to the shore")


func _past_plank_jet(from: Vector3, to: Vector3) -> void:
	await _bot.go(from)
	await _bot.wait_at(from, func() -> bool: return _jet("JetE").get_time_to_fire() > 2.3)
	await _through(to)


func _to_the_island() -> void:
	await _bot.go(_at("ShoreA", -2.5, 3.6))
	for rock: String in ["RockA", "RockB", "RockC"]:
		await _hop(rock)
	await _bot.go(_at("Island", 0.0, 1.2))


func _to_the_summit() -> void:
	await _past_wall_jet("TubeC", "JetF", _coin(9, _at("TubeC", 0.0, 8.4)))
	await _past_wall_jet("TubeC", "JetG", _coin(10, _at("TubeC", 0.0, 16.0)))
	await _past_wall_jet("TubeC", "JetH", _coin(11, _at("TubeC", 0.0, 24.0)))
	await _bot.go(_coin(12, _at("CaveCFloor", 0.0, 3.0)))
	await _ride_geyser("GeyserC", "LedgeC")
	await _bot.go(_coin(13, _at("LedgeC", 2.0, 4.5)))
	await _ride_geyser("GeyserD", "Summit")
	# The middle, between the two jets, is always safe.
	var summit: Vector3 = _at("GeyserD", 0.0)
	await _bot.go(summit + Vector3(-10.5, 0.0, 0.0))
	await _through(summit + Vector3(-17.0, 0.0, 0.0))
	await _bot.go(_coin(14, summit + Vector3(-18.0, 0.0, 0.0)))
	await _bot.go(_coin(15, summit + Vector3(-18.0, 0.0, 0.0)))
	var goal: Vector3 = (_level.get_node("Goal") as Node3D).global_position
	await _bot.go(goal + Vector3(2.5, 0.0, 0.0))
	await _bot.go(goal)


## Every coin left behind can still be reached: each ledge ends right above the
## floor below, and the rest leads both ways.
func _test_way_back() -> void:
	print("  -- the ways back")
	await _open(false)
	for drop: PackedStringArray in [["LedgeC", "CaveCFloor"], ["LedgeB", "Island"], ["LedgeA", "CaveAFloor"]] as Array[PackedStringArray]:
		await _put_ball(_at(drop[0], 0.0, 3.0) + Vector3.UP * 0.8)
		await _through(_at(drop[0], 0.0, -1.0))
		await _bot.wait_at(_at(drop[0], 0.0, -1.8), func() -> bool:
			return _level.ball.is_on_ground() and _level.ball.global_position.y < _at(drop[0], 0.0).y - 2.0)
		_check(_bot.falls == 0 and absf(_level.ball.global_position.y - _at(drop[1], 0.0).y) < 1.0, "from %s down to %s" % [drop[0], drop[1]])
	await _put_ball(_at("Island", 0.0, 1.2) + Vector3.UP * 0.8)
	for rock: String in ["RockC", "RockB", "RockA"]:
		await _hop(rock)
	await _bot.go(_at("ShoreA", -2.5, 2.0))
	await _bot.go(_at("TubeB", -1.7, 27.0))
	await _bot.go(_at("TubeB", -1.7, 19.0))
	await _bot.go(_at("TubeB", 1.2, 18.4))
	await _bot.wait_at(_at("TubeB", 1.7, 17.8), func() -> bool: return _jet("JetD").get_time_to_fire() > 1.9)
	await _through(_at("TubeB", 1.7, 11.5))
	await _bot.go(_at("TubeB", 1.2, 9.6))
	await _bot.go(_at("TubeB", -1.7, 9.0))
	await _bot.go(_at("LedgeA", 0.0, 7.5))
	_check(_bot.falls == 0 and _flat_distance(_level.ball.global_position, _at("LedgeA", 0.0, 7.5)) < 1.5, "and back along the river")
	await _close()


func _test_hidden() -> void:
	print("  -- the shard's hiding place")
	await _open(false)
	var shard: Vector3 = (_level.get_node("StarShard") as Node3D).global_position
	for piece: String in ["StartPad", "TubeAFloor", "CaveAFloor", "LedgeA", "CausewayA", "CausewayB", "CausewayC", "ShoreA", "ShardIslet", "ShardLedge", "Island", "LedgeB", "TubeCFloor", "CaveCFloor", "LedgeC", "LedgeCFar", "Summit"]:
		var floor_piece: Node3D = _level.get_node("Stage/" + piece)
		var is_hidden: bool = true
		for across: float in [-0.4, 0.0, 0.4]:
			for along: float in [0.1, 0.5, 0.9]:
				for height: float in [0.5, 3.3]:
					var from: Vector3 = floor_piece.to_global(Vector3(across * float(floor_piece.get("width")), height, -along * float(floor_piece.get("length"))))
					var sight := PhysicsRayQueryParameters3D.create(from, shard, StagePiece.STAGE_LAYER)
					if _level.get_world_3d().direct_space_state.intersect_ray(sight).is_empty():
						is_hidden = false
						print("       seen from %s" % from)
		_check(is_hidden, "no shard to be seen from %s" % piece)
	await _close()


## Pip rides each geyser that leads to another tube, with the wind on top of it
## and tilting all the way in every direction: he has to come down in its cave.
func _test_flying() -> void:
	print("  -- Pip flying")
	var progress: PlayerProgress = root.get_node(^"GameProgress")
	var chosen: String = progress.selected_character
	progress.selected_character = "pip"
	await _open(true)
	_level.fall_damage = 0  # it may land in the lava as often as it likes
	for jet: Node in _level.find_children("Jet*", "Area3D", true, false):
		jet.queue_free()  # only the layout counts here
	var caves: Dictionary[String, String] = {"GeyserA": "CaveA", "GeyserB": "CaveB", "GeyserS": "CaveB", "GeyserR": "Room"}
	for from: String in caves:
		var cave := AABB()
		for wall: Node in _level.get_node("Stage").find_children(caves[from] + "*", "StaticBody3D", true, false):
			if wall is RockBlock:
				var size: Vector3 = (wall as RockBlock).size
				var box := AABB((wall as Node3D).global_position - size * Vector3(0.5, 0.0, 0.5), size)
				cave = cave.merge(box) if cave.has_volume() else box
		# The shard's shaft leads out of the second cave, and nowhere else.
		var shaft := AABB(Vector3(8.0, 10.0, -50.0), Vector3(30.0, 20.0, 24.0))
		var highest: float = -INF
		var escapes: int = 0
		for turn in 12:
			for delay: float in [0.0, 0.5, 0.9]:
				var flight: PackedVector3Array = await _fly_from(from, TAU * turn / 12.0, delay)
				highest = maxf(highest, flight[0].y)
				# Back into the tube it came from is fine, but not on top of it.
				var is_back: bool = flight[1].y < _at(from, 0.0).y + 3.0
				if not cave.has_point(flight[1]) and not is_back and not shaft.has_point(flight[1]):
					print("       ends at %s" % flight[1])
					escapes += 1
		_check(escapes == 0, "from %s he never gets out of the cave (%.1f m of %.1f)" % [from, highest - cave.position.y, cave.size.y])
	progress.selected_character = chosen
	await _close()


## The highest point of the flight, and where it ends.
func _fly_from(geyser_name: String, heading: float, delay: float) -> PackedVector3Array:
	var ball: Ball = _level.ball
	var geyser: Geyser = _level.get_node("Stage/" + geyser_name)
	var tilt: Vector3 = Vector3.DOWN.rotated(Vector3.RIGHT.rotated(Vector3.UP, heading), deg_to_rad(23.0))
	_level.tilt_controller.input_enabled = false
	_press(false)
	ball.set_gravity_direction(Vector3.DOWN)
	ball.reset_to(Transform3D(Basis.IDENTITY, geyser.global_position + Vector3.UP * 0.7))
	await ball.teleported
	((ball.get_node("Handling") as CharacterHandling).power).reset()
	geyser._set_phase(Geyser.Phase.ERUPTING)
	geyser._time = geyser.calm_time + geyser.warning_time
	for _i in 60:
		if ball.linear_velocity.y > 10.0:
			break
		await physics_frame
	var highest: Vector3 = ball.global_position
	for i in 400:
		if i == int(delay * 60.0) + 2:
			_press(true)
		ball.set_gravity_direction(tilt)
		await physics_frame
		if ball.global_position.y > highest.y:
			highest = ball.global_position
		if i > 70 and (ball.is_on_ground() or _level.state != Level.State.PLAYING):
			break
	_press(false)
	var end: Vector3 = ball.global_position
	for _i in 400:
		if _level.state == Level.State.PLAYING:
			break
		await physics_frame
	return [highest, end]


## Waits on the spring until it throws the ball, then steers it onto the floor above.
func _ride_geyser(geyser_name: String, floor_name: String) -> void:
	var geyser: Geyser = _level.get_node("Stage/" + geyser_name)
	await _bot.wait_at(geyser.global_position, func() -> bool: return _level.ball.linear_velocity.y > 10.0)
	var landing: Vector3 = geyser.global_transform * Vector3(0.0, 0.0, -geyser.carry)
	await _bot.wait_at(landing, func() -> bool: return _level.ball.is_on_ground() and _level.ball.linear_velocity.y < 1.0)
	_check(_level.ball.global_position.y > _at(floor_name, 0.0).y, "%s throws the ball onto %s" % [geyser_name, floor_name])


## Waits in a safe spot before the jet until there's time to get past.
func _past_wall_jet(tube: String, jet: String, spot: Vector3) -> void:
	await _bot.go(spot)
	await _bot.wait_at(spot, func() -> bool: return _jet(jet).get_time_to_fire() > 1.9)
	var across: float = (_level.get_node("Stage/" + tube) as Node3D).to_local(spot).x
	await _through(_at(tube, across * 0.8, _along(tube, jet) + 2.0))


func _jet(jet: String) -> FireJet:
	return _level.get_node("Stage/" + jet) as FireJet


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
		_check("geyser" in _level.intro_dialogue.pages[0], "the intro explains geysers")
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
